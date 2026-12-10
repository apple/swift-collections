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

// Large hash tables keep one control byte per bucket. A control byte of zero
// marks an empty bucket; occupied buckets have their high bit set, with the
// low 7 bits holding a tag derived from the top bits of the item's hash value.
//
// Lookups scan control bytes in groups of `groupWidth`, using SWAR tricks
// to find candidate buckets whose tag matches the one we're looking for. This
// way we only need to compare keys in buckets that are likely to hold a match.
//
// The table still uses linear probing (with Robin Hood insertions and
// backward-shift deletions), so collision chains are always contiguous runs of
// occupied buckets. Groups are loaded at arbitrary (unaligned) bucket offsets;
// to allow this near the end of the table, the first `groupWidth` control
// bytes are mirrored after the last bucket.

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
