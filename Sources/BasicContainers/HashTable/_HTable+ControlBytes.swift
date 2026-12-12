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

#if !COLLECTIONS_SINGLE_MODULE
import InternalCollectionsUtilities
#endif

// Large hash tables keep one control byte per bucket:
//
// - `0x00` marks an empty bucket,
// - `0x7F` marks a deleted bucket (a tombstone), and
// - occupied buckets have their high bit set, with the low 7 bits holding a
//   tag derived from the top bits of the item's hash value.
//
// Lookups scan control bytes in groups of `groupWidth`, using SWAR tricks
// to find candidate buckets whose tag matches the one we're looking for. This
// way we only need to compare keys in buckets that are likely to hold a match.
//
// Like Swiss tables, we probe a sequence of groups that start at the item's
// ideal bucket, then jump ahead by triangular multiples of `groupWidth`. A
// lookup can stop at the first group that contains an empty bucket. (Every
// item is placed in the first group along its probe sequence that has a free
// bucket.) This keeps clustering low even at high load factors.
//
// Removing an item leaves behind a tombstone, unless no probe sequence could
// possibly have passed through its bucket. Tombstones are purged by rehashing
// the table in place whenever they would leave too few empty buckets.
//
// Groups are loaded at arbitrary (unaligned) bucket offsets; to allow this
// near the end of the table, the first `groupWidth` control bytes are mirrored
// after the last bucket.
//
// Alternative probing schemes we tried (Dec 2026), none of which were faster:
//
// - Aligning groups to multiples of `groupWidth` lengthens probe sequences,
//   and it makes more removals leave tombstones.
// - Aligned groups with double hashing (deriving the stride from the hash
//   value) shortens unsuccessful probes by ~15%, but its extra arithmetic
//   makes lookups 4-13% slower and churn 5-25% slower.
// - Skipping the adjacent group (growing the stride by `3 * groupWidth`)
//   also shortens unsuccessful probes by ~15%, but it gave no measurable
//   speedup, slightly increased the tombstone rate, and looked slower in
//   cache-bound tables.

extension _HTable {
  /// The number of control bytes processed at once during lookups.
  @_alwaysEmitIntoClient
  @safe
  package static var groupWidth: Int {
    @_transparent get { 8 }
  }

  /// The control byte that marks an empty bucket.
  @_alwaysEmitIntoClient
  @safe
  package static var emptyControlByte: UInt8 {
    @_transparent get { 0 }
  }

  /// The control byte that marks a deleted bucket (a tombstone).
  @_alwaysEmitIntoClient
  @safe
  package static var deletedControlByte: UInt8 {
    @_transparent get { 0x7F }
  }

  /// Returns the control byte value for an item with the given hash value.
  /// The result always has its high bit set.
  @_transparent
  @usableFromInline
  @safe
  package static func tag(forHashValue hashValue: Int) -> UInt8 {
    // We use the top bits, as the bottom bits determine the ideal bucket.
    let h = UInt(bitPattern: hashValue) &>> UInt(UInt.bitWidth &- 7)
    return 0x80 | UInt8(truncatingIfNeeded: h)
  }
}

extension _HTable.Bitmap {
  @_transparent
  @usableFromInline
  package func controlByte(at bucket: Bucket) -> UInt8 {
    assert(isValid(bucket))
    return unsafe _controlBytes.unsafelyUnwrapped[bucket.offset]
  }

  /// Update the control byte for the given bucket, including its mirror copy
  /// (if any).
  @_transparent
  @usableFromInline
  package func setControlByte(at bucket: Bucket, to value: UInt8) {
    assert(isValid(bucket))
    let bytes = unsafe _controlBytes.unsafelyUnwrapped
    let w = UInt(bitPattern: _HTable.groupWidth)
    // For buckets below `groupWidth`, this addresses the mirror copy;
    // otherwise it addresses the bucket itself. (`_bucketCount > groupWidth`.)
    let mirror = ((bucket._offset &- w) & (_bucketCount &- 1)) &+ w
    unsafe bytes[bucket.offset] = value
    unsafe bytes[Int(bitPattern: mirror)] = value
  }

  /// Returns the occupancy bits for the bucket range covered by the specified
  /// bitmap word.
  @_transparent
  @usableFromInline
  package func _word(_ word: Int) -> Word {
    unsafe _HTable._occupancyWord(
      UnsafePointer(_controlBytes.unsafelyUnwrapped),
      bucketCount: _bucketCount,
      word: word)
  }
}

extension _HTable {
  /// Synthesize a word of occupancy bits from the control bytes of the
  /// corresponding range of buckets.
  @inlinable
  @inline(__always)
  @unsafe
  package static func _occupancyWord(
    _ bytes: UnsafePointer<UInt8>,
    bucketCount: UInt,
    word: Int
  ) -> Word {
    let start = UInt(bitPattern: word) &<< Word.wordShift
    assert(start < bucketCount)
    let end = Swift.min(start &+ Word._capacity, bucketCount)
    var result: UInt = 0
    var i = start
    while i < end {
      let group = unsafe Group(bytes + Int(bitPattern: i))
      result |= UInt(truncatingIfNeeded: group.occupiedBits) &<< (i &- start)
      i &+= UInt(bitPattern: groupWidth)
    }
    return Word(result)
  }
}

extension _HTable {
  /// A group of `groupWidth` consecutive control bytes, loaded into a
  /// single integer (in little-endian order, i.e., the lowest byte corresponds
  /// to the first bucket).
  @frozen
  @usableFromInline
  @safe
  package struct Group {
    @usableFromInline
    package var bits: UInt64

    @_alwaysEmitIntoClient
    @_transparent
    @unsafe
    package init(_ start: UnsafePointer<UInt8>) {
      self.bits = unsafe UInt64(
        littleEndian: UnsafeRawPointer(start).loadUnaligned(as: UInt64.self))
    }

    @_alwaysEmitIntoClient
    @_transparent
    package static var _lows: UInt64 { 0x0101_0101_0101_0101 }

    @_alwaysEmitIntoClient
    @_transparent
    package static var _highs: UInt64 { 0x8080_8080_8080_8080 }

    /// Returns a mask with the high bit set in every byte whose control byte
    /// may be equal to `tag`. This can return false positives, but only in
    /// bytes that follow a true match.
    @_alwaysEmitIntoClient
    @_transparent
    package func matches(_ tag: UInt8) -> UInt64 {
      let x = bits ^ (Self._lows &* UInt64(tag))
      return (x &- Self._lows) & ~x & Self._highs
    }

    /// Returns a mask with the high bit set in every byte that corresponds to
    /// an empty bucket.
    @_alwaysEmitIntoClient
    @_transparent
    package var empties: UInt64 {
      // Empty bytes are the only ones with both of their top two bits clear.
      ~bits & ~(bits &<< 1) & Self._highs
    }

    /// Returns a mask with the high bit set in every byte that corresponds to
    /// an empty or deleted bucket.
    @_alwaysEmitIntoClient
    @_transparent
    package var emptiesOrDeleted: UInt64 {
      ~bits & Self._highs
    }

    /// Returns the occupied bits of the group, packed into its lowest
    /// `groupWidth` bits.
    @_alwaysEmitIntoClient
    @_transparent
    package var occupiedBits: UInt64 {
      (((bits &>> 7) & Self._lows) &* 0x0102_0408_1020_4080) &>> 56
    }
  }
}
