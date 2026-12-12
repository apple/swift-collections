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

extension _HTable {
  @inlinable
  @_lifetime(borrow self)
  package func makeBucketIterator(
    from start: Bucket = Bucket(offset: 0)
  ) -> BucketIterator {
  BucketIterator(table: self, startingAt: start)
  }

  /// Returns an iterator over the buckets in the range `start ..< end`.
  /// (In small tables, buckets past `count` are not part of the iteration.)
  @inlinable
  @_lifetime(borrow self)
  package func makeBucketIterator(
    from start: Bucket, to end: Bucket
  ) -> BucketIterator {
    BucketIterator(table: self, startingAt: start, endingAt: end)
  }

  /// An iterator construct for visiting a chain of buckets within the hash
  /// table. This is a convenient tool for implementing linear probing.
  ///
  /// Beyond merely providing bucket values, bucket iterators can also tell
  /// you their current opposition within the hash table, and (for mutable hash
  /// tables) they allow you update the value of the currently visited bucket.
  /// (This is useful when implementing simple insertions, for example.)
  ///
  /// - Warning: Like `UnsafeHandle`, `BucketIterator` does not have
  ///     ownership of its underlying storage buffer. You must not escape
  ///     iterator values outside the closure call that produced the original
  ///     hash table.
  @usableFromInline
  @safe
  package struct BucketIterator: ~Escapable {
    @usableFromInline
    package typealias Bucket = _HTable.Bucket
    @usableFromInline
    package typealias Word = _HTable.Word

    /// The control bytes of the table we are iterating over, or nil if the
    /// table is small.
    @_alwaysEmitIntoClient
    package let _controlBytes: UnsafePointer<UInt8>?

    /// The number of buckets in the table (zero for small tables).
    @_alwaysEmitIntoClient
    package let _bucketCount: UInt

    /// The bucket at which iteration ends. This may precede the end of the
    /// table.
    @_alwaysEmitIntoClient
    package let _endBucket: Bucket

    @_alwaysEmitIntoClient
    package var _bucket: Bucket

    /// The occupancy bits of the word containing `_bucket`, with bits of
    /// buckets preceding `_bucket` or following `_endBucket` cleared.
    /// (Unused in small tables.)
    ///
    /// Keeping the word unshifted lets us find and skip entire runs of
    /// occupied buckets with a handful of instructions.
    @_alwaysEmitIntoClient
    package var _bits: UInt

    /// Create a new iterator starting at the specified bucket, and running
    /// until the end of the table.
    @_effects(releasenone)
    @inlinable
    @_lifetime(borrow table)
    package init(table: borrowing _HTable, startingAt bucket: Bucket) {
      self.init(
        table: table,
        startingAt: bucket,
        // Note: small tables end at `count`, not capacity!
        endingAt: table.isSmall ? Bucket(offset: table.count) : table.endBucket)
    }

    /// Create a new iterator over the buckets in `bucket ..< end`.
    @_effects(releasenone)
    @inlinable
    @_lifetime(borrow table)
    package init(
      table: borrowing _HTable,
      startingAt bucket: Bucket,
      endingAt end: Bucket
    ) {
      assert(table.isValid(bucket) || bucket == table.endBucket)
      assert(table.isSmall
        ? end.offset <= table.count
        : end <= table.endBucket)
      self._bucket = bucket
      self._endBucket = end
      self._bits = 0
      if let bytes = unsafe table._controlBytes {
        unsafe self._controlBytes = .init(bytes)
        self._bucketCount = table.bucketCount
        if bucket < end {
          self._bits = unsafe _loadWord() & (~0 &<< bucket.bit)
        }
      } else {
        unsafe self._controlBytes = nil
        self._bucketCount = 0
      }
    }
  }
}

extension _HTable.BucketIterator {
  /// Returns the occupancy bits of the word containing `_bucket`, excluding
  /// buckets at or after `_endBucket`.
  @_alwaysEmitIntoClient
  @_transparent
  internal func _loadWord() -> UInt {
    assert(!isAtEnd)
    var bits = unsafe _HTable._occupancyWord(
      _controlBytes.unsafelyUnwrapped,
      bucketCount: _bucketCount,
      word: _bucket.word
    ).value
    let remainder = _endBucket._offset &- _wordStart
    if remainder < Word._capacity {
      bits &= (1 &<< remainder) &- 1
    }
    return bits
  }

  /// The offset of the first bucket in the word containing `_bucket`.
  @_alwaysEmitIntoClient
  @_transparent
  internal var _wordStart: UInt {
    _bucket._offset & ~Word.wordMask
  }

  @usableFromInline
  @_transparent
  package var currentBucket: Bucket {
    _bucket
  }

  @usableFromInline
  @_transparent
  package var isAtEnd: Bool {
    _bucket >= _endBucket
  }

  @usableFromInline
  @_transparent
  package var isOccupied: Bool {
    assert(!isAtEnd)
    if unsafe _controlBytes == nil { return true }
    return _bits & (1 &<< _bucket.bit) != 0
  }

  @inlinable
  @_lifetime(self: copy self)
  package mutating func advanceToEnd() {
    _bucket = _endBucket
    _bits = 0
  }

  /// Move to the start of the next word, loading its occupancy bits.
  /// Returns false if this reaches the end of the table.
  @inlinable
  @discardableResult
  @_lifetime(self: copy self)
  package mutating func _advanceToNextWord() -> Bool {
    assert(!isAtEnd)
    _bucket.advanceToNextWord()
    if isAtEnd {
      advanceToEnd()
      return false
    }
    if unsafe _controlBytes != nil {
      _bits = unsafe _loadWord()
    }
    return true
  }

  @inlinable
  @discardableResult
  @_lifetime(self: copy self)
  package mutating func advanceToNextBit() -> Bool {
    assert(!isAtEnd)
    _bucket._offset &+= 1
    if isAtEnd {
      advanceToEnd()
      return false
    }
    guard unsafe _controlBytes != nil else { return true }
    if _bucket.isOnWordBoundary {
      _bits = unsafe _loadWord()
    } else {
      _bits &= ~0 &<< _bucket.bit
    }
    return true
  }

  /// If the current bucket is already occupied, this does nothing.
  @inlinable
  @discardableResult
  @_lifetime(self: copy self)
  package mutating func advanceToOccupied() -> Bool {
    if isAtEnd { return false }
    if unsafe _controlBytes == nil {
      return true
    }
    while _bits == 0 {
      guard _advanceToNextWord() else { return false }
    }
    // Buckets preceding `_bucket` are clear, so this never moves backwards.
    _bucket._offset = _wordStart | UInt(bitPattern: _bits.trailingZeroBitCount)
    return true
  }

  /// If the current bucket is already occupied, this does nothing.
  @inlinable
  @discardableResult
  @_lifetime(self: copy self)
  package mutating func advanceToOccupied(
    maxCount: Int
  ) -> Bool {
    var remainder = UInt(bitPattern: maxCount)
    if isAtEnd { return false }
    if unsafe _controlBytes == nil {
      let delta = Swift.min(_endBucket._offset &- _bucket._offset, remainder)
      _bucket._offset &+= delta
      return true
    }
    while true {
      // Skipped buckets are all unoccupied, so `_bits` needs no updates.
      if _bits != 0 {
        let next = _wordStart | UInt(bitPattern: _bits.trailingZeroBitCount)
        _bucket._offset &+= Swift.min(next &- _bucket._offset, remainder)
        return true
      }
      let distance = Word._capacity &- _bucket.bit
      if remainder < distance {
        _bucket._offset &+= remainder
        if isAtEnd {
          advanceToEnd()
          return false
        }
        return true
      }
      remainder &-= distance
      guard _advanceToNextWord() else { return false }
      if remainder == 0 { return true }
    }
  }

  /// If the current bucket is already unoccupied, this does nothing.
  @inlinable
  @discardableResult
  @_lifetime(self: copy self)
  package mutating func advanceToUnoccupied() -> Bool {
    advanceToUnoccupied(maxCount: .max)
  }

  /// If the current bucket is already unoccupied, this does nothing.
  @inlinable
  @discardableResult
  @_lifetime(self: copy self)
  package mutating func advanceToUnoccupied(
    maxCount: Int
  ) -> Bool {
    assert(maxCount > 0)
    assert(!isAtEnd)
    var remainder = UInt(bitPattern: maxCount)
    if unsafe _controlBytes == nil {
      let delta = Swift.min(_endBucket._offset &- _bucket._offset, remainder)
      _bucket._offset &+= delta
      return false
    }
    while true {
      // Bits preceding `_bucket` are clear in `_bits`, so they must be
      // masked out here.
      let empties = ~_bits & (~0 &<< _bucket.bit)
      if empties != 0 {
        let next = _wordStart | UInt(bitPattern: empties.trailingZeroBitCount)
        _bucket._offset &+= Swift.min(next &- _bucket._offset, remainder)
        if isAtEnd {
          // Buckets at or after `_endBucket` are reported as empty.
          advanceToEnd()
          return false
        }
        _bits &= ~0 &<< _bucket.bit
        return true
      }
      let distance = Word._capacity &- _bucket.bit
      if remainder < distance {
        _bucket._offset &+= remainder
        _bits &= ~0 &<< _bucket.bit
        return true
      }
      remainder &-= distance
      guard _advanceToNextWord() else { return false }
      if remainder == 0 { return true }
    }
  }

  @inlinable
  @_lifetime(self: copy self)
  package mutating func nextOccupiedRegion(
    maxCount: Int = .max
  ) -> Range<Bucket>? {
    assert(maxCount > 0)
    if unsafe _controlBytes != nil {
      // Fast path: look for a run of occupied buckets that ends within the
      // current word. Adding the lowest set bit to `_bits` carries through
      // the entire run, so the run ends at the lowest set bit of `sum`, and
      // `_bits & sum` clears it. (If the run reaches the top of the word,
      // `sum` overflows to zero.)
      let bits = _bits
      let sum = bits &+ (bits & (0 &- bits))
      let first = UInt(bitPattern: bits.trailingZeroBitCount)
      let end = UInt(bitPattern: sum.trailingZeroBitCount)
      if sum != 0, end &- first <= UInt(bitPattern: maxCount) {
        let base = _wordStart
        _bucket._offset = base | end
        _bits = bits & sum
        return unsafe Range(uncheckedBounds: (
          Bucket(offset: base | first), _bucket))
      }
    }
    guard self.advanceToOccupied() else { return nil }
    assert(self.isOccupied)
    let start = self.currentBucket
    self.advanceToUnoccupied(maxCount: maxCount)
    let end = self.currentBucket
    return unsafe Range(uncheckedBounds: (start, end))
  }

  @inlinable
  @_lifetime(self: copy self)
  package mutating func nextUnoccupiedRegion(
    maxCount: Int = .max
  ) -> Range<Bucket>? {
    assert(maxCount > 0)
    guard !isAtEnd, self.advanceToUnoccupied() else { return nil }
    assert(!self.isOccupied)
    let start = self.currentBucket
    self.advanceToOccupied(maxCount: maxCount)
    let end = self.currentBucket
    return unsafe Range(uncheckedBounds: (start, end))
  }
}

extension _HTable {
  /// Call `body` on each occupied bucket in the table, in increasing order.
  ///
  /// This is considerably faster than using a `BucketIterator`, as it does
  /// not need to maintain iteration state between calls: in large tables, it
  /// collects the occupancy bits of a word's worth of buckets at a time, and
  /// directly visits the occupied buckets among them.
  @inlinable
  @inline(__always)
  package func forEachOccupiedBucket(_ body: (Bucket) -> Void) {
    var remaining = self.count
    guard remaining > 0 else { return }
    guard let bytes = unsafe _controlBytes else {
      // Small tables keep their items in a contiguous prefix of buckets.
      for i in 0 ..< remaining {
        body(Bucket(offset: i))
      }
      return
    }
    // Visit one word's worth of buckets at a time. (Going word by word rather
    // than group by group makes the inner loop's exit easier to predict.)
    let bucketCount = self.bucketCount
    var word = 0
    var base: UInt = 0
    while true {
      var bits = unsafe Self._occupancyWord(
        UnsafePointer(bytes), bucketCount: bucketCount, word: word
      ).value
      while bits != 0 {
        body(Bucket(offset: base &+ UInt(bits.trailingZeroBitCount)))
        remaining &-= 1
        if remaining == 0 { return }
        bits &= bits &- 1
      }
      word &+= 1
      base &+= Word._capacity
    }
  }
}
