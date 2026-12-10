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
  /// Create a hole at the specified occupied bucket without marking it as
  /// unoccupied or restoring the hash table's other invariants. After a hole
  /// is created, the table remains in an inconsistent state until one of
  /// `resolveHole` or `finalizeHole` is called on the same bucket.
  @usableFromInline
  @unsafe
  package mutating func createHole(
    at bucket: Bucket
  ) {
    assert(isOccupied(bucket))
    unsafe _count &-= 1
  }

  /// Restore hash table invariants after a hole was created by `createHole`.
  ///
  /// In large tables, this marks the bucket deleted (leaving a tombstone),
  /// unless no probe sequence could possibly have passed through it, in which
  /// case we can simply mark it empty. In small tables, this moves the last
  /// item into the hole.
  ///
  /// - Returns: The bucket that became unoccupied.
  @usableFromInline
  @discardableResult
  @unsafe
  package mutating func resolveHole(
    at bucket: Bucket,
    mover: (Bucket, Bucket) -> Void,
  ) -> Bucket {
    if isSmall {
      return unsafe finalizeHole(at: bucket, mover: mover)
    }
    assert(isOccupied(bucket))

    // Probes only ever continue past groups that have no empty buckets. If
    // there is no run of `groupWidth` non-empty buckets that includes this
    // bucket, then no probe could have ever passed through it, and we don't
    // need a tombstone. (Once a group becomes free of empty buckets, it stays
    // that way until the next rehash, so it is enough to check the current
    // state.)
    let bytes = unsafe _controlBytes.unsafelyUnwrapped
    let mask = bucketCount &- 1
    let w = UInt(bitPattern: Self.groupWidth)
    let before = unsafe Group(
      bytes + Int(bitPattern: (bucket._offset &- w) & mask)).empties
    let after = unsafe Group(bytes + bucket.offset).empties
    // The number of consecutive non-empty buckets just before `bucket`, and
    // starting at `bucket`.
    let nonEmptyBefore = before.leadingZeroBitCount &>> 3
    let nonEmptyAfter = after.trailingZeroBitCount &>> 3
    if nonEmptyBefore &+ nonEmptyAfter < Self.groupWidth {
      bitmap.clearOccupied(bucket)
    } else {
      bitmap.setControlByte(at: bucket, to: Self.deletedControlByte)
      _tombstoneCount &+= 1
    }
    return bucket
  }

  /// Finalize the hole at the given bucket, by moving it to some other position
  /// (if needed), then marking it as empty.
  ///
  /// This does not fully restore the hash table to a usable state, but it
  /// does enough to allow the hash table to get resized.
  @discardableResult
  @usableFromInline
  @unsafe
  package mutating func finalizeHole(
    at bucket: Bucket,
    mover: (Bucket, Bucket) -> Void,
  ) -> Bucket {
    assert(isValid(bucket))
    if isSmall {
      let last = Bucket(offset: self.count) // Note: _count was decreased by createHole
      _maxProbeLength = self.count
      guard bucket < last else { return bucket }
      mover(last, bucket)
      return last
    }
    bitmap.clearOccupied(bucket)
    return bucket
  }
}
