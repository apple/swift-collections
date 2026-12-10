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

@usableFromInline
@frozen
@safe
package struct _HTable: ~Copyable {
  @usableFromInline
  package typealias Word = _UnsafeBitSet._Word

  @_alwaysEmitIntoClient
  @unsafe // FIXME: Only mutations are unsafe
  package var _count: Int

  @_alwaysEmitIntoClient
  @unsafe // FIXME: Only mutations are unsafe
  package var _capacity: Int

  /// Control bytes, one per bucket, followed by a copy of the first
  /// `groupWidth` control bytes (to allow unaligned group loads near the end).
  /// (See `_HTable+ControlBytes.swift` for the encoding.)
  ///
  /// This is nil for small (unhashed) tables.
  @_alwaysEmitIntoClient
  @unsafe
  package let _controlBytes: UnsafeMutablePointer<UInt8>?

  /// The number of buckets marked deleted (tombstones). Always zero in small
  /// tables.
  @_alwaysEmitIntoClient
  @safe
  package var _tombstoneCount: Int

  /// Storage for `_maxProbeLength`. (This is narrower than `Int` so that it
  /// packs together with `scale`.)
  @_alwaysEmitIntoClient
  @safe
  package var _maxProbeLengthStorage: UInt32

  @_alwaysEmitIntoClient
  @safe
  package let scale: UInt8

  // FIXME: Add a reservedScale for UniqueSet/UniqueDictonary

  @inlinable
  @safe
  internal init(
    _capacity: Int,
    scale: UInt8
  ) {
    assert(
      _capacity >= Self.minimumCapacity(forScale: scale)
      && _capacity <= Self.maximumCapacity(forScale: scale))
    unsafe self._count = 0
    unsafe self._capacity = _capacity
    self._tombstoneCount = 0
    self._maxProbeLengthStorage = 0
    self.scale = scale
    if scale == 0 {
      unsafe self._controlBytes = nil
    } else {
      assert(scale >= Self.minimumScale && scale <= Self.maximumScale)
      let byteCount = _HTable.controlByteCount(forScale: scale)
      let bytes = UnsafeMutablePointer<UInt8>.allocate(capacity: byteCount)
      unsafe bytes.initialize(repeating: 0, count: byteCount)
      unsafe self._controlBytes = bytes
    }
  }

  @inlinable
  @safe
  internal init(capacity: Int) {
    assert(capacity >= 0)
    self.init(
      _capacity: capacity,
      scale: Self.minimumScale(forCapacity: capacity))
  }

  @inlinable
  @safe
  internal init(minimumCapacity: Int) {
    precondition(minimumCapacity >= 0, "Capacity must be nonnegative")
    let p = Self.dynamicStorageParameters(minimumCapacity: minimumCapacity)
    self.init(_capacity: p.capacity, scale: p.scale)
  }


  @_alwaysEmitIntoClient
  deinit {
    unsafe _controlBytes?.deallocate()
  }
}

extension _HTable {
  /// For small tables, this is the same as `count`. For large tables, this is
  /// the maximum number of groups probed by any insertion since the last time
  /// the table was cleared or rehashed. Lookups never need to probe more
  /// groups than this.
  ///
  /// This saturates at `UInt32.max`, which stands for an unknown (unbounded)
  /// probe length.
  @_alwaysEmitIntoClient
  @safe
  package var _maxProbeLength: Int {
    @_transparent
    get {
      _maxProbeLengthStorage == .max ? .max : Int(_maxProbeLengthStorage)
    }
    @_transparent
    set {
      _maxProbeLengthStorage = UInt32(clamping: newValue)
    }
  }

  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var isSmall: Bool {
    unsafe _controlBytes == nil
  }

  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var count: Int {
    unsafe _assumeNonNegative(_count)
  }

  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var capacity: Int {
    unsafe _assumeNonNegative(_capacity)
  }

  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var isEmpty: Bool {
    count == 0
  }

  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var isFull: Bool {
    count == capacity
  }


  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var wordCount: Int {
    if isSmall { return 0 }
    return Word.wordCount(forBitCount: bucketCount)
  }
}

extension _HTable {
  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var startBucket: Bucket {
    Bucket(offset: 0)
  }

  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var endBucket: Bucket {
    Bucket(offset: bucketCount)
  }

  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var storageCapacity: Int {
    if isSmall { return capacity }
    return 1 &<< scale
  }

  @_alwaysEmitIntoClient
  @_transparent
  @safe
  package var bucketCount: UInt {
    UInt(bitPattern: storageCapacity)
  }

  @_transparent
  @inlinable
  @safe
  package func isValid(_ bucket: Bucket) -> Bool {
    bucket._offset < bucketCount
  }

  @_transparent
  @inlinable
  @safe
  package func wrapBucket(after bucket: inout Bucket) {
    assert(isValid(bucket))
    bucket._offset &+= 1
    if bucket._offset == bucketCount {
      bucket._offset = 0
    }
  }

  @_transparent
  @inlinable
  @safe
  package func formBucket(after bucket: inout Bucket) {
    assert(isValid(bucket))
    bucket._offset &+= 1
  }

  @inlinable
  @safe
  package var bitmap: Bitmap {
    @_lifetime(borrow self)
    get {
      Bitmap(table: self)
    }
  }

  @_transparent
  @inlinable
  @safe
  package func isOccupied(_ bucket: Bucket) -> Bool {
    if isSmall { return bucket._offset < count }
    return bitmap.isOccupied(bucket)
  }
}

extension _HTable {
  @_transparent
  @usableFromInline
  @safe
  internal func idealBucket(forHashValue hashValue: Int) -> Bucket {
    let hashValue = UInt(truncatingIfNeeded: hashValue)
    return Bucket(offset: hashValue & (bucketCount &- 1))
  }
}

extension _HTable {
  @usableFromInline
  @safe
  package mutating func clear() {
    unsafe self._count = 0
    self.bitmap.clearAll()
    self._maxProbeLength = 0
    self._tombstoneCount = 0
  }
}

extension _HTable {
  @usableFromInline
  @safe
  package func isTriviallyIdentical(to other: borrowing Self) -> Bool {
    unsafe self._count == other._count
    && self._capacity == other._capacity
    && self._controlBytes == other._controlBytes
    && self._maxProbeLengthStorage == other._maxProbeLengthStorage
    && self._tombstoneCount == other._tombstoneCount
    && self.scale == other.scale
  }
}
