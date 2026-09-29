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

#if compiler(>=6.4) && UnstableContainersPreview

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  /// Adds an element to the end of the array.
  ///
  /// If the array does not have sufficient capacity to hold any more elements,
  /// then this reallocates the array's storage to grow its capacity, using a
  /// geometric growth rate.
  ///
  /// - Parameter item: The element to append to the collection.
  ///
  /// - Complexity: O(1) as amortized over many invocations on the same array.
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func append(_ newItem: consuming Element) {
    // FIXME: We have to spell out the switch for any appends because we don't
    //        have `@once` closures yet.
    switch consume self {
    case .small(var s):
      guard s.isFull else {
        s._appendUnchecked(newItem)
        self = .small(s)
        return
      }
      
      var l = s._spill()
      fallthrough
      
    case .large(var l):
      l.append(newItem)
      self = .large(l)
    }
  }
}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  /// Append a given number of items to the end of this array by populating
  /// an output span.
  ///
  /// If the array does not have sufficient capacity to hold the requested
  /// number of new elements, then this reallocates the array's storage to
  /// grow its capacity, using a geometric growth rate.
  ///
  /// If the callback fails to fully populate its output span or if
  /// it throws an error, then the array keeps all items that were
  /// successfully initialized before the callback terminated the insertion.
  ///
  /// - Parameters:
  ///    - newItemCount: The number of items to append to the array.
  ///    - initializer: A callback that gets called at most once to directly
  ///       populate newly reserved storage within the array. The function
  ///       is allowed to initialize fewer than `uninitializedCount` items.
  ///       The array is appended however many items the callback adds to the
  ///       output span before it returns (or before it throws an error).
  ///
  /// - Complexity: O(`uninitializedCount`)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func append<E: Error>(
    addingCount newItemCount: Int,
    initializingWith initializer: (inout OutputSpan<Element>) throws(E) -> Void
  ) throws(E) {
    switch consume self {
    case .small(var s):
      if s.freeCapacity >= newItemCount {
        self = .small(.init())
        
        defer {
          self = .small(s)
          s = .init()
        }

        try s.append(addingCount: newItemCount, initializingWith: initializer)
        return
      }

      var l = s._spill(adding: newItemCount)
      fallthrough

    case .large(var l):
      self = .large(.init())

      defer {
        self = .large(l)
        l = .init()
      }

      try l.append(addingCount: newItemCount, initializingWith: initializer)
    }
  }
}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  /// Moves the elements of a buffer to the end of this array, leaving the
  /// buffer uninitialized.
  ///
  /// If the array does not have sufficient capacity to hold all items in the
  /// buffer, then this reallocates the array's storage to grow its capacity,
  /// using a geometric growth rate.
  ///
  /// - Parameters:
  ///    - items: A fully initialized buffer whose contents to move into
  ///        the array.
  ///
  /// - Complexity: O(`count` + `items.count`)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func append(
    moving items: UnsafeMutableBufferPointer<Element>
  ) {
    switch consume self {
    case .small(var s):
      if s.freeCapacity >= items.count {
        s._appendUnchecked(moving: items)
        self = .small(s)
        return
      }

      var l = s._spill(adding: items.count)
      fallthrough

    case .large(var l):
      l.append(moving: items)
      self = .large(l)
    }
  }

  /// Moves the elements of a output span to the end of this array, leaving the
  /// span empty.
  ///
  /// If the array does not have sufficient capacity to hold all new items,
  /// then this reallocates the array's storage to grow its capacity,
  /// using a geometric growth rate.
  ///
  /// - Parameters:
  ///    - items: An output span whose contents need to be appended to this array.
  ///
  /// - Complexity: O(`items.count`)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func append(
    moving items: inout OutputSpan<Element>
  ) {
    items.withUnsafeMutableBufferPointer {
      let buffer = $0._extracting(first: $1)
      append(moving: buffer)
    }
  }
}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: Copyable {
  /// Copies the elements of a buffer to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold all items
  /// in the source buffer, then this automatically grows the array's
  /// capacity, using a geometric growth rate.
  ///
  /// - Parameters:
  ///    - newElements: A fully initialized buffer whose contents to copy into
  ///       the array.
  ///
  /// - Complexity: O(`newElements.count`) when amortized over many
  ///     invocations on the same array.
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func append(
    copying newElements: UnsafeBufferPointer<Element>
  ) {
    switch consume self {
    case .small(var s):
      if s.freeCapacity >= newElements.count {
        s._appendUnchecked(copying: newElements)
        self = .small(s)
        return
      }

      var l = s._spill(adding: newElements.count)
      fallthrough

    case .large(var l):
      l.append(copying: newElements)
      self = .large(l)
    }
  }

  /// Copies the elements of a buffer to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold enough elements,
  /// then this reallocates the array's storage to extend its capacity, using
  /// a geometric growth rate.
  ///
  /// - Parameters:
  ///    - newElements: A fully initialized buffer whose contents to copy into
  ///       the array.
  ///
  /// - Complexity: O(`newElements.count`) when amortized over many
  ///     invocations on the same array.
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func append(
    copying newElements: UnsafeMutableBufferPointer<Element>
  ) {
    unsafe append(copying: UnsafeBufferPointer(newElements))
  }

  /// Copies the elements of a span to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold enough elements,
  /// then this reallocates the array's storage to extend its capacity, using a
  /// geometric growth rate.
  ///
  /// - Parameters:
  ///    - newElements: A span whose contents to copy into the array.
  ///
  /// - Complexity: O(`newElements.count`) when amortized over many
  ///     invocations on the same array.
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func append(copying newElements: Span<Element>) {
    newElements.withUnsafeBufferPointer {
      append(copying: $0)
    }
  }

  /// Copies the elements of a sequence to the end of this array.
  ///
  /// If the array does not have sufficient capacity to hold enough elements,
  /// then this reallocates the array's storage to extend its capacity, using
  /// a geometric growth rate. If the input sequence does not provide a precise
  /// estimate of its count, then the array's storage may need to be resized
  /// more than once.
  ///
  /// - Parameters:
  ///    - newElements: The new elements to copy into the array.
  ///
  /// - Complexity: O(*m*), where *m* is the length of `newElements`, when
  ///     amortized over many invocations over the same array.
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func append(copying newElements: some Sequence<Element>) {
    switch consume self {
    case .small(let s):
      // Unconditionally spill. We don't know many elements are in the sequence
      // and individually pushing items to the small case only to get halfway
      // and realize we need to spill anyways feels bad.
      //
      // FIXME: We could utilize `underestimatedCount` or
      // `withContiguousStorageIfAvailable`.
      var l = s._spill()
      fallthrough

    case .large(var l):
      l.append(copying: newElements)
      self = .large(l)
    }
  }
}

#endif
