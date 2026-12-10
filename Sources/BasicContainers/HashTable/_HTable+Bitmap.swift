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
  @usableFromInline
  @frozen
  @safe
  package struct Bitmap: ~Copyable, ~Escapable {
    @usableFromInline
    package typealias Bucket = _HTable.Bucket

    @_alwaysEmitIntoClient
    package let _controlBytes: UnsafeMutablePointer<UInt8>?

    @_alwaysEmitIntoClient
    package let _bucketCount: UInt

    @_alwaysEmitIntoClient
    @_lifetime(borrow table)
    package init(table: borrowing _HTable) {
      unsafe self._controlBytes = table._controlBytes
      self._bucketCount = table.isSmall ? 0 : table.bucketCount
    }
  }
}

extension _HTable.Bitmap {
  @usableFromInline
  package typealias Word = _HTable.Word

  /// The number of (synthesized) occupancy words covering this table.
  @_alwaysEmitIntoClient
  @_transparent
  package var _wordCount: Int {
    Word.wordCount(forBitCount: _bucketCount)
  }

  @_transparent
  @inlinable
  @safe
  package func isValid(_ bucket: Bucket) -> Bool {
    bucket._offset < _bucketCount
  }

  @_transparent
  @inlinable
  package func isOccupied(_ bucket: Bucket) -> Bool {
    controlByte(at: bucket) != _HTable.emptyControlByte
  }

  @_transparent
  @inlinable
  package func clearOccupied(_ bucket: Bucket) {
    setControlByte(at: bucket, to: _HTable.emptyControlByte)
  }

  @_transparent
  @inlinable
  package func clearAll() {
    guard let bytes = unsafe _controlBytes else { return }
    unsafe bytes.update(
      repeating: _HTable.emptyControlByte,
      count: Int(bitPattern: _bucketCount) &+ _HTable.groupWidth)
  }

  @_alwaysEmitIntoClient
  package func occupiedCount() -> Int {
    var c = 0
    for i in 0 ..< _wordCount {
      c += _word(i).count
    }
    return c
  }

  @inlinable
  package func firstOccupiedBucket(from start: Bucket) -> Bucket? {
    guard isValid(start) else { return nil }

    var word = start.word
    var bits = _word(word)
    bits.removeAll(upTo: start.bit)

    while true {
      if let bit = bits.firstMember {
        return Bucket(word: word, bit: bit)
      }
      word &+= 1
      if word >= _wordCount {
        return nil
      }
      bits = _word(word)
    }
  }

  @inlinable
  package func firstOccupiedBucket(
    from start: Bucket, limit: Bucket
  ) -> Bucket {
    assert(isValid(start) && start <= limit && limit.word <= _wordCount)
    var word = start.word
    var bits = _word(word)
    bits.removeAll(upTo: start.bit)
    while word < limit.word {
      if let bit = bits.firstMember {
        return Bucket(word: word, bit: bit)
      }
      word &+= 1
      bits = word < _wordCount ? _word(word) : .empty
    }
    bits.removeAll(from: limit.bit)
    if let bit = bits.firstMember {
      return Bucket(word: word, bit: bit)
    }
    return limit
  }

  /// Note: If the bitmap has fewer than Word.capacity bits, then this may
  /// report an unoccupied bit beyond the end of its actual size.
  @inlinable
  package func collisionChainEnd(from start: Bucket) -> Bucket {
    assert(isOccupied(start))
    var word = start.word
    var bits = _word(word)
    bits.insertAll(upTo: start.bit)
    var wrapped = false
    while true {
      bits.formComplement()
      if let bit = bits.firstMember {
        return Bucket(word: word, bit: bit)
      }
      word &+= 1
      if word >= _wordCount {
        precondition(!wrapped, "Corrupt hash table")
        wrapped = true
        word = 0
      }
      bits = _word(word)
    }
  }

  /// Note: If the bitmap has fewer than Word.capacity bits, then this may
  /// report an unoccupied bit beyond the end of its actual size.
  internal func _nextOccupiedChunkEnd(
    from start: Bucket,
    maxCount: Int
  ) -> Bucket {
    assert(isValid(start))
    var word = start.word
    var bits = _word(word)
    bits.insertAll(upTo: start.bit)
    var remainder = Swift.min(
      UInt(bitPattern: maxCount) &+ start.bit,
      UInt(bitPattern: (_wordCount &- start.word) &* Word.capacity))
    while true {
      bits.formComplement()
      if let bit = bits.firstMember {
        return Bucket(word: word, bit: Swift.min(bit, remainder))
      }
      if remainder < Word.capacity {
        break
      }
      word &+= 1
      remainder &-= Word._capacity
      guard remainder > 0 else { break }
      assert(word < _wordCount)
      bits = _word(word)
    }
    return Bucket(word: word, bit: remainder)
  }

  @usableFromInline
  package func nextOccupiedRegion(
    from bucket: inout Bucket,
    maxCount: Int,
    limit: Bucket
  ) -> Range<Bucket> {
    assert(isOccupied(bucket))
    assert(bucket <= limit)
    assert(maxCount > 0)
    let end = self._nextOccupiedChunkEnd(
      from: bucket,
      maxCount: Swift.min(maxCount, limit.offset &- bucket.offset))
    let result = unsafe Range(uncheckedBounds: (bucket, end))
    if isValid(end), !isOccupied(end) {
      bucket = firstOccupiedBucket(from: end, limit: limit)
    } else {
      bucket = end
    }
    return result
  }
}
