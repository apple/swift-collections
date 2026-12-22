//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2024 - 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

#if !COLLECTIONS_SINGLE_MODULE
import InternalCollectionsUtilities
import SpanPreview
#endif

@available(SwiftStdlib 5.0, *)
extension RigidArray where Element: ~Copyable {
  @_alwaysEmitIntoClient
  @unsafe
  internal mutating func _appendUnchecked(_ item: consuming Element) {
    unsafe _storage.initializeElement(at: _count, to: item)
    unsafe _count &+= 1
  }

  /// Adds an element to the end of the array.
  ///
  /// If the array does not have sufficient capacity to hold any more elements,
  /// then this triggers a runtime error.
  ///
  /// - Parameter item: The element to append to the collection.
  ///
  /// - Complexity: O(1)
  @inlinable
  public mutating func append(_ item: consuming Element) {
    precondition(!isFull, "RigidArray capacity overflow")
    unsafe _appendUnchecked(item)
  }

  /// Adds an element to the end of the array, if possible.
  ///
  /// If the array does not have sufficient capacity to hold any more elements,
  /// then this returns the given item without appending it; otherwise it
  /// returns nil.
  ///
  /// - Parameter item: The element to append to the array.
  /// - Returns: `item` if the array is full; otherwise nil.
  ///
  /// - Complexity: O(1)
  @inlinable
  public mutating func pushLast(_ item: consuming Element) -> Element? {
    if isFull { return item }
    unsafe _appendUnchecked(item)
    return nil
  }
}

@available(SwiftStdlib 5.0, *)
extension RigidArray where Element: ~Copyable {
  /// Append a given number of items to the end of this array by populating
  /// an output span.
  ///
  /// If the array does not have sufficient capacity to store the new items in
  /// the buffer, then this triggers a runtime error.
  ///
  /// If the callback fails to fully populate its output span or if
  /// it throws an error, then the array keeps all items that were
  /// successfully initialized before the callback terminated the insertion.
  ///
  /// - Parameters:
  ///    - newItemCount: The number of items to append to the array.
  ///    - initializer: A callback that gets called at most once to directly
  ///       populate newly reserved storage within the array. The function
  ///       is allowed to initialize fewer than `newItemCount` items.
  ///       The array is appended however many items the callback adds to
  ///       the output span before it returns (or before it throws an error).
  /// - Returns: A valid index range addressing the newly inserted items.
  /// - Complexity: O(`newItemCount`)
  @_alwaysEmitIntoClient
  @discardableResult
  public mutating func append<E: Error>(
    addingCount newItemCount: Int,
    initializingWith initializer: (inout OutputSpan<Element>) throws(E) -> Void
  ) throws(E) -> Range<Int> {
    precondition(newItemCount >= 0, "Cannot add a negative number of items")
    precondition(freeCapacity >= newItemCount, "RigidArray capacity overflow")
    let buffer = unsafe _freeSpace._extracting(first: newItemCount)
    var span = unsafe OutputSpan(buffer: buffer, initializedCount: 0)
    defer {
      unsafe _count &+= unsafe span.finalize(for: buffer)
      span = OutputSpan()
    }
    try initializer(&span)
    return unsafe Range(uncheckedBounds: (count, count &+ span.count))
  }
}

@available(SwiftStdlib 5.0, *)
extension RigidArray where Element: ~Copyable {
  @_alwaysEmitIntoClient
  @unsafe
  internal mutating func _appendUnchecked(
    moving items: UnsafeMutableBufferPointer<Element>
  ) -> Range<Int> {
    guard items.count > 0 else {
      return unsafe Range(uncheckedBounds: (self.count, self.count))
    }
    let c = unsafe _freeSpace._moveInitializePrefix(from: items)
    assert(c == items.count)
    let origCount = self.count
    unsafe _count &+= items.count
    return unsafe Range(uncheckedBounds: (origCount, self.count))
  }

  /// Moves the elements of a buffer to the end of this array, leaving the
  /// buffer uninitialized.
  ///
  /// If the array does not have sufficient capacity to hold all items in the
  /// buffer, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - items: A fully initialized buffer whose contents to move into
  ///        the array.
  /// - Returns: A valid index range addressing the newly inserted items.
  /// - Complexity: O(`items.count`)
  @_alwaysEmitIntoClient
  @discardableResult
  @unsafe
  public mutating func append(
    moving items: UnsafeMutableBufferPointer<Element>
  ) -> Range<Int> {
    precondition(items.count <= freeCapacity, "RigidArray capacity overflow")
    return unsafe _appendUnchecked(moving: items)
  }

#if UnstableContainersPreview
  /// Moves the elements of a input span to the end of this array, leaving the
  /// span empty.
  ///
  /// If the array does not have sufficient capacity to hold all items in its
  /// storage, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - items: An input span whose contents need to be appended to this array.
  /// - Returns: A valid index range addressing the newly inserted items.
  /// - Complexity: O(`items.count`)
  @_alwaysEmitIntoClient
  @discardableResult
  public mutating func append(
    moving items: inout InputSpan<Element>
  ) -> Range<Int> {
    // FIXME: Remove this when `InputSpan` starts conforming to RangeReplaceableContainer
    unsafe items.withUnsafeMutableBufferPointer { buffer, count in
      let source = unsafe buffer._extracting(last: count)
      count = 0
      return unsafe self.append(moving: source)
    }
  }
#endif

  /// Moves the elements of an output span to the end of this array, leaving the
  /// span empty.
  ///
  /// If the array does not have sufficient capacity to hold all items in its
  /// storage, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - items: An output span whose contents need to be appended to this array.
  /// - Returns: A valid index range addressing the newly inserted items.
  /// - Complexity: O(`items.count`)
  @_alwaysEmitIntoClient
  @discardableResult
  public mutating func append(
    moving items: inout OutputSpan<Element>
  ) -> Range<Int> {
    // FIXME: Remove this when `OutputSpan` starts conforming to RangeReplaceableContainer
    precondition(items.count <= freeCapacity, "RigidArray capacity overflow")
    return unsafe items.withUnsafeMutableBufferPointer { buffer, count in
      let source = unsafe buffer._extracting(first: count)
      count = 0
      return unsafe _appendUnchecked(moving: source)
    }
  }

  /// Appends the elements of a given array to the end of this array by moving
  /// them between the containers. On return, the input array becomes empty, but
  /// it is not destroyed, and it preserves its original storage capacity.
  ///
  /// If the target array does not have sufficient capacity to hold all items
  /// in the source array, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - items: An array whose items to move to the end of this array.
  /// - Returns: A valid index range addressing the newly inserted items.
  /// - Complexity: O(`items.count`)
  @_alwaysEmitIntoClient
  @discardableResult
  public mutating func append(
    moving items: inout RigidArray<Element>
  ) -> Range<Int> {
    // FIXME: Remove this; RangeReplaceableContainer provides a more general algorithm
    items.edit { span in
      self.append(moving: &span)
    }
  }
}

@available(SwiftStdlib 5.0, *)
extension RigidArray {
  @_alwaysEmitIntoClient
  @unsafe
  internal mutating func _appendUnchecked(
    copying newElements: UnsafeBufferPointer<Element>
  ) -> Range<Int> {
    guard newElements.count > 0 else {
      return unsafe Range(uncheckedBounds: (self.count, self.count))
    }
    unsafe _freeSpace.baseAddress.unsafelyUnwrapped.initialize(
      from: newElements.baseAddress.unsafelyUnwrapped, count: newElements.count)
    let origCount = self.count
    unsafe _count &+= newElements.count
    return unsafe Range(uncheckedBounds: (origCount, self.count))
  }

  /// Copies the elements of a buffer to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold all items in the
  /// buffer, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - newElements: A fully initialized buffer whose contents to copy into
  ///       the array.
  /// - Returns: A valid index range addressing the newly inserted items.
  /// - Complexity: O(`newElements.count`)
  @_alwaysEmitIntoClient
  @discardableResult
  @unsafe
  public mutating func append(
    copying newElements: UnsafeBufferPointer<Element>
  ) -> Range<Int> {
    precondition(
      newElements.count <= freeCapacity,
      "RigidArray capacity overflow")
    return unsafe _appendUnchecked(copying: newElements)
  }

  /// Copies the elements of a buffer to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold all items in the
  /// buffer, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - items: A fully initialized buffer whose contents to copy into
  ///        the array.
  /// - Returns: A valid index range addressing the newly inserted items.
  /// - Complexity: O(`items.count`)
  @_alwaysEmitIntoClient
  @discardableResult
  @unsafe
  public mutating func append(
    copying items: UnsafeMutableBufferPointer<Element>
  ) -> Range<Int> {
    unsafe self.append(copying: UnsafeBufferPointer(items))
  }

  /// Copies the elements of a span to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold all items in the
  /// span, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - items: A span whose contents to copy into the array.
  /// - Returns: A valid index range addressing the newly inserted items.
  /// - Complexity: O(`items.count`)
  @_alwaysEmitIntoClient
  @discardableResult
  public mutating func append(copying items: Span<Element>) -> Range<Int> {
    precondition(items.count <= freeCapacity, "RigidArray capacity overflow")
    return items.withUnsafeBufferPointer { source in
      unsafe _appendUnchecked(copying: source)
    }
  }

  @_alwaysEmitIntoClient
  @inline(__always)
  internal mutating func _append<S: Sequence<Element>>(
    prefixOf items: S
  ) -> S.Iterator {
    let (it, c) = unsafe items._copyContents(initializing: _freeSpace)
    unsafe _count += c
    return it
  }

#if compiler(>=6.4)
  @available(SwiftStdlib 6.4, *)
  @inlinable
  internal mutating func _append<
    Source: Iterable & ~Copyable & ~Escapable
  >(
    copying newElements: borrowing Source
  ) throws(Source.Failure)
  where Source.Element == Element {
    let target = unsafe _freeSpace
    unsafe try newElements._copyContents(intoPrefixOf: target, count: &_count)
  }
#endif

#if compiler(>=6.4)
  /// Copies the elements of a borrowing sequence to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold all items in the
  /// source sequence, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - newElements: A container whose contents to copy into the array.
  ///
  /// - Complexity: O(`newElements.count`)
  @available(SwiftStdlib 6.4, *)
  @_alwaysEmitIntoClient
  @inline(__always)
  public mutating func append<
    Source: Iterable & ~Copyable & ~Escapable
  >(
    copying newElements: borrowing Source
  ) throws(Source.Failure)
  where Source.Element == Element {
    try _append(copying: newElements)
  }
#endif

  /// Copies the elements of a sequence to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold all items in the
  /// sequence, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - newElements: The new elements to copy into the array.
  ///
  /// - Complexity: O(*m*), where *m* is the length of `newElements`.
  @_alwaysEmitIntoClient
  public mutating func append(copying newElements: some Sequence<Element>) {
    let done: Void? = newElements.withContiguousStorageIfAvailable { buffer in
      unsafe self.append(copying: buffer)
      return
    }
    if done != nil { return }

    var it = self._append(prefixOf: newElements)
    precondition(it.next() == nil, "RigidArray capacity overflow")
  }

#if compiler(>=6.4)
  /// Copies the elements of a borrowing sequence to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold all items in the
  /// source sequence, then this triggers a runtime error.
  ///
  /// - Parameters:
  ///    - newElements: The new elements to copy into the array.
  ///
  /// - Complexity: O(*m*), where *m* is the length of `newElements`.
  @available(SwiftStdlib 6.4, *)
  @_alwaysEmitIntoClient
  @inline(__always)
  public mutating func append<
    Source: Iterable & Sequence<Element>
  >(
    copying newElements: Source
  ) throws(Source.Failure)
  where Source.Element == Element {
    try _append(copying: newElements)
  }
#endif
}
