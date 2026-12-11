//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

extension _HTable {
  @usableFromInline
  internal mutating func insertNew_Small(
    swapper: (Bucket) -> Void,
  ) -> Bucket {
    assert(isSmall)
    if self.count > 0 {
      // Scramble order by swapping the new item in the middle of the table.
      swapper(Bucket(offset: self.count / 2))
    }
    let r = Bucket(offset: self.count)
    unsafe _count &+= 1
    _maxProbeLength = self.count
    return r
  }


  /// The maximum number of buckets that may be occupied or deleted at any
  /// time in a large table. Insertions that would exceed this limit first
  /// purge tombstones by rehashing the table in place.
  ///
  /// This leaves at least 1/16th of buckets empty. Given our maximum load
  /// factor of 7/8, this also guarantees room for at least `bucketCount / 16`
  /// tombstones between rehashes, so that repeatedly removing and inserting
  /// items in a full table costs amortized O(1) time per operation.
  @_transparent
  @usableFromInline
  internal var _maxUsedBucketCount: Int {
    Int(bitPattern: bucketCount &- bucketCount &>> 4)
  }

  /// Returns true if inserting `newItemCount` new items might trigger an
  /// in-place rehash that wouldn't reclaim enough tombstones to be worth it.
  /// Containers that can grow their storage should do so instead.
  ///
  /// This follows Abseil's heuristic: we only rehash in place if the table
  /// would be at most 25/32 full afterwards. Otherwise repeated insertions and
  /// removals in a nearly full table would keep rehashing it at short
  /// intervals. Tables that never see removals are unaffected, as they have no
  /// tombstones.
  @inlinable
  @inline(__always)
  package func _shouldGrowBeforeInserting(_ newItemCount: Int) -> Bool {
    guard _tombstoneCount > 0, !isSmall else { return false }
    let used = count &+ _tombstoneCount &+ newItemCount
    guard used > _maxUsedBucketCount else { return false }
    // `bucketCount * 25 / 32`, calculated without overflowing.
    let b = bucketCount
    let limit = (b &>> 5) &* 25 &+ ((b & 31) &* 25) &>> 5
    return count &+ newItemCount > Int(bitPattern: limit)
  }

  /// Mark a free bucket as occupied by a new item with the specified hash
  /// value, and return it. The new item isn't already in the table.
  ///
  /// - Parameter hashGenerator: A closure that returns the hash value of the
  ///    item in an occupied bucket.
  /// - Parameter mover: A closure that moves the item in the first bucket
  ///    into the (uninitialized) second bucket.
  /// - Parameter swapper: A closure that swaps the items in two occupied
  ///    buckets.
  /// - Returns: The bucket the caller must initialize with the new item.
  @usableFromInline
  internal mutating func insertNew_Large(
    hashValue: Int,
    hashGenerator: (Bucket) -> Int,
    mover: (Bucket, Bucket) -> Void,
    swapper: (Bucket, Bucket) -> Void,
  ) -> Bucket {
    assert(!isSmall)
    assert(!isFull)
    if let bucket = _claimFreeBucket(forHashValue: hashValue) {
      return bucket
    }
    rehashInPlace(hashGenerator: hashGenerator, mover: mover, swapper: swapper)
    return _claimFreeBucket(forHashValue: hashValue)!
  }

  /// Mark the first free bucket along the probe sequence for the given hash
  /// value as occupied, and return it. Returns nil without changing anything
  /// if this would require using an empty bucket beyond
  /// `_maxUsedBucketCount`.
  @usableFromInline
  internal mutating func _claimFreeBucket(
    forHashValue hashValue: Int
  ) -> Bucket? {
    assert(!isSmall)
    let bytes = unsafe _controlBytes.unsafelyUnwrapped
    let mask = bucketCount &- 1
    var start = idealBucket(forHashValue: hashValue)._offset
    var stride: UInt = 0
    var probes = 1
    while true {
      let group = unsafe Group(bytes + Int(bitPattern: start))
      var free = group.emptiesOrDeleted
      if free != 0 {
        if _tombstoneCount != 0 {
          // Any free bucket in this group will do, but reusing a tombstone
          // delays the next rehash.
          let deleted = free & ~group.empties
          if deleted != 0 { free = deleted }
        }
        let i = UInt(bitPattern: free.trailingZeroBitCount &>> 3)
        let bucket = Bucket(offset: (start &+ i) & mask)
        if unsafe bytes[bucket.offset] == Self.deletedControlByte {
          _tombstoneCount &-= 1
        } else if count &+ _tombstoneCount >= _maxUsedBucketCount {
          return nil
        }
        bitmap.setControlByte(
          at: bucket, to: Self.tag(forHashValue: hashValue))
        unsafe _count &+= 1
        if probes > _maxProbeLength { _maxProbeLength = probes }
        return bucket
      }
      stride &+= UInt(bitPattern: Self.groupWidth)
      start = (start &+ stride) & mask
      probes &+= 1
    }
  }

  /// Purge all tombstones by rehashing every item in place, without
  /// allocating new storage.
  ///
  /// This uses the algorithm from Abseil's `drop_deletes_without_resize`.
  /// We first mark every occupied bucket as deleted (meaning "not yet
  /// placed"), and every other bucket as empty. Then we visit each unplaced
  /// item, and find the first free bucket along its probe sequence:
  ///
  /// - If that bucket is in the same group as the item's current bucket,
  ///   the item can stay where it is.
  /// - If it's empty, we move the item there.
  /// - Otherwise it holds another unplaced item; we swap the two items, then
  ///   repeat the process for the item we just swapped in.
  @usableFromInline
  internal mutating func rehashInPlace(
    hashGenerator: (Bucket) -> Int,
    mover: (Bucket, Bucket) -> Void,
    swapper: (Bucket, Bucket) -> Void,
  ) {
    assert(!isSmall)
    let bytes = unsafe _controlBytes.unsafelyUnwrapped
    let n = Int(bitPattern: bucketCount)
    let mask = bucketCount &- 1
    let w = UInt(bitPattern: Self.groupWidth)
    // Mark occupied buckets as deleted and everything else as empty, eight
    // buckets at a time: `0x80...` becomes `0x7F`, anything else `0x00`.
    let raw = UnsafeMutableRawPointer(bytes)
    var k = 0
    while k < n {
      let word = unsafe raw.loadUnaligned(fromByteOffset: k, as: UInt64.self)
      let occupied = (word & Group._highs) &>> 7
      unsafe raw.storeBytes(
        of: occupied &* UInt64(Self.deletedControlByte),
        toByteOffset: k, as: UInt64.self)
      k &+= 8
    }
    for i in 0 ..< Self.groupWidth {
      unsafe bytes[n &+ i] = bytes[i]
    }
    _tombstoneCount = 0
    _maxProbeLength = 0

    // Visit unplaced items in bucket order, eight buckets at a time. We
    // load each word of control bytes only once, and keep track of changes to
    // it in `unplaced`. (Reloading it after every store would be slow.)
    // Words before the current one never contain unplaced items.
    k = 0
    while k < n {
      let group = unsafe Group(bytes + k)
      var unplaced = group.emptiesOrDeleted & ~group.empties
      while unplaced != 0 {
        let i = k &+ unplaced.trailingZeroBitCount &>> 3
        let bucket = Bucket(offset: i)
        let hashValue = hashGenerator(bucket)
        let tag = Self.tag(forHashValue: hashValue)
        let ideal = idealBucket(forHashValue: hashValue)._offset

        // Find the first free bucket along the probe sequence.
        var start = ideal
        var stride: UInt = 0
        var probes = 1
        var free = unsafe Group(bytes + Int(bitPattern: start)).emptiesOrDeleted
        while free == 0 {
          stride &+= w
          start = (start &+ stride) & mask
          probes &+= 1
          free = unsafe Group(bytes + Int(bitPattern: start)).emptiesOrDeleted
        }
        let target = Bucket(
          offset: (start &+ UInt(bitPattern: free.trailingZeroBitCount &>> 3)) & mask)
        if probes > _maxProbeLength { _maxProbeLength = probes }

        // Probe groups partition offsets from the ideal bucket into
        // `groupWidth`-sized blocks.
        let currentBlock = ((bucket._offset &- ideal) & mask) / w
        let targetBlock = ((target._offset &- ideal) & mask) / w
        if currentBlock == targetBlock {
          bitmap.setControlByte(at: bucket, to: tag)
          unplaced &= unplaced &- 1
        } else if unsafe bytes[target.offset] == Self.emptyControlByte {
          mover(bucket, target)
          bitmap.setControlByte(at: target, to: tag)
          bitmap.setControlByte(at: bucket, to: Self.emptyControlByte)
          unplaced &= unplaced &- 1
        } else {
          // `target` holds another unplaced item. Swap them, then process the
          // swapped-in item next.
          swapper(bucket, target)
          bitmap.setControlByte(at: target, to: tag)
          let d = target._offset &- UInt(bitPattern: k)
          if d < 8 {
            unplaced &= ~(0x80 &<< (d &<< 3))
          }
        }
      }
      k &+= 8
    }
  }
}
