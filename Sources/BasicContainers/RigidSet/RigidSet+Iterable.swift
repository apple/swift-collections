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

#if compiler(>=6.4) && UnstableHashedContainers

@available(SwiftStdlib 5.0, *)
extension RigidSet: Iterable where Element: ~Copyable {
  @inlinable
  public var underestimatedCount: Int { count }
  
  @inlinable
  public func _customContainsEquatableElement(
    _ element: borrowing Element
  ) -> Bool? {
    self.contains(element)
  }

  @inlinable
  @_lifetime(borrow self)
  public borrowing func makeBorrowingIterator() -> BorrowingIterator {
    BorrowingIterator(_set: self)
  }

  @_alwaysEmitIntoClient
  package borrowing func _validateIterator(
    _ iterator: borrowing BorrowingIterator
  ) -> Bool {
    unsafe iterator._baseAddress == UnsafePointer(self._members)
    && iterator._bucketIterator._controlBytes == UnsafePointer(self._table._controlBytes)
  }

  @frozen
  @safe
  public struct BorrowingIterator:
    BorrowingIteratorProtocol,
    ~Copyable,
    ~Escapable
  {
    @_alwaysEmitIntoClient
    @unsafe
    package var _baseAddress: UnsafePointer<Element>?

    @_alwaysEmitIntoClient
    package var _bucketIterator: _HTable.BucketIterator

    @_alwaysEmitIntoClient
    @_lifetime(borrow _set)
    @safe
    package init(
      _set: borrowing RigidSet<Element>
    ) {
      unsafe self._baseAddress = .init(_set._members)
      self._bucketIterator = unsafe _set._table.makeBucketIterator()
    }

    @_alwaysEmitIntoClient
    @_lifetime(borrow _set)
    @unsafe
    package init(
      _set: borrowing RigidSet<Element>,
      from start: Index,
      to end: Index
    ) {
      unsafe self._baseAddress = .init(_set._members)
      self._bucketIterator = unsafe _set._table.makeBucketIterator(
        from: start._bucket, to: end._bucket)
    }

    @_alwaysEmitIntoClient
    @_lifetime(copy self)
    @unsafe
    internal func _span(from start: _Bucket, to end: _Bucket) -> Span<Element> {
      let items = unsafe UnsafeBufferPointer(
        start: _baseAddress.unsafelyUnwrapped + start.offset,
        count: end.offset - start.offset)
      return unsafe _overrideLifetime(Span(_unsafeElements: items), copying: self)
    }
    
    /// The bucket holding the next item to be returned, or the end bucket if
    /// there are no more items.
    @_alwaysEmitIntoClient
    @_lifetime(self: copy self)
    package mutating func _currentBucket() -> _Bucket {
      guard _bucketIterator.advanceToOccupied() else {
        return _bucketIterator._endBucket
      }
      return _bucketIterator.currentBucket
    }

    @_alwaysEmitIntoClient
    @_lifetime(&self)
    public mutating func nextSpan(maxCount: Int = .max) -> Span<Element> {
      precondition(maxCount > 0, "maxCount must be positive")
      guard
        let region = _bucketIterator.nextOccupiedRegion(maxCount: maxCount)
      else {
        return .init()
      }
      return unsafe _span(from: region.lowerBound, to: region.upperBound)
    }
  }
}

#endif
