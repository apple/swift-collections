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
@frozen
public enum SmallArray<
  let capacity: Int,
  Element: ~Copyable & BitwiseMovable
>: ~Copyable {
  case small(FixedArray<capacity, Element>)
  case large(UniqueArray<Element>)
}

@available(SwiftStdlib 6.4, *)
extension SmallArray: Sendable where Element: Sendable {}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  internal func _borrow<R: ~Copyable, E: Error>(
    small: (borrowing FixedArray<capacity, Element>) throws(E) -> R,
    large: (borrowing UniqueArray<Element>) throws(E) -> R
  ) throws(E) -> R {
    switch self {
    case .small(let s):
      try small(s)
    case .large(let l):
      try large(l)
    }
  }
  
  // Note: You cannot perform any resizing operations in the small case.
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  internal mutating func _mutate<R: ~Copyable, E: Error>(
    small: (inout FixedArray<capacity, Element>) throws(E) -> R,
    large: (inout UniqueArray<Element>) throws(E) -> R
  ) throws(E) -> R {
    switch consume self {
    case .small(var s):
      self = .small(.init())

      defer {
        self = .small(s)
        s = .init()
      }
      
      let r = try small(&s)
      return r
    case .large(var l):
      self = .large(.init())

      defer {
        self = .large(l)
        l = .init()
      }

      let r = try large(&l)
      return r
    }
  }
}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  internal var _items: UnsafeMutableBufferPointer<Element> {
    _borrow(
      small: { $0._items },
      large: { $0._storage._items }
    )
  }

  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  internal var _freeSpace: UnsafeMutableBufferPointer<Element> {
    _borrow(
      small: { $0._freeSpace },
      large: { $0._storage._freeSpace }
    )
  }

  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  internal var _smallIsFull: Bool {
    _borrow(
      small: { $0.isFull },
      large: { _ in false }
    )
  }
}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  /// The maximum number of elements this rigid array can hold.
  ///
  /// - Complexity: O(1)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  @_transparent
  public var capacity: Int {
    _assumeNonNegative(
      _borrow(
        small: { _ in capacity },
        large: { $0.capacity }
      )
    )
  }

  /// The number of additional elements that can be added to this array without
  /// exceeding its storage capacity.
  ///
  /// - Complexity: O(1)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  @_transparent
  public var freeCapacity: Int {
    _assumeNonNegative(
      _borrow(
        small: { $0.freeCapacity },
        large: { $0.freeCapacity }
      )
    )
  }

  /// A Boolean value indicating whether this rigid array is fully populated.
  ///
  /// If this property returns true, then the array's storage is at capacity,
  /// and it cannot accommodate any additional elements.
  ///
  /// - Complexity: O(1)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  @_transparent
  public var isFull: Bool {
    freeCapacity == 0
  }
}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  /// A span over the elements of this array, providing direct read-only access.
  ///
  /// - Complexity: O(1)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public var span: Span<Element> {
    @_lifetime(borrow self)
    @_transparent
    get {
      let result = unsafe Span(_unsafeElements: _items)
      return unsafe _overrideLifetime(result, borrowing: self)
    }
  }

  /// A mutable span over the elements of this array, providing direct
  /// mutating access.
  ///
  /// - Complexity: O(1)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public var mutableSpan: MutableSpan<Element> {
    @_lifetime(&self)
    @_transparent
    mutating get {
      let result = unsafe MutableSpan(_unsafeElements: _items)
      return unsafe _overrideLifetime(result, mutating: &self)
    }
  }

  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  @_lifetime(borrow self)
  internal func _span(in range: Range<Int>) -> Span<Element> {
    span.extracting(range)
  }

  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  @_lifetime(&self)
  internal mutating func _mutableSpan(
    in range: Range<Int>
  ) -> MutableSpan<Element> {
    let result = unsafe MutableSpan(_unsafeElements: _items.extracting(range))
    return unsafe _overrideLifetime(result, mutating: &self)
  }
}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  /// Arbitrarily edit the storage underlying this array by invoking a
  /// user-supplied closure with a mutable `OutputSpan` view over it.
  ///
  /// This method calls its function argument at most once, allowing it to
  /// arbitrarily modify the contents of the output span it is given.
  /// The argument is free to add, remove or reorder any items; however,
  /// it is not allowed to replace the span or change its capacity.
  ///
  /// When the function argument finishes (whether by returning or throwing an
  /// error) the rigid array instance is updated to match the final contents of
  /// the output span.
  ///
  /// - Parameter body: A function that edits the contents of this array through
  ///    an `OutputSpan` argument. This method invokes this function
  ///    at most once.
  /// - Returns: This method returns the result of its function argument.
  /// - Complexity: Adds O(1) overhead to the complexity of the function
  ///    argument.
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func edit<E: Error, R: ~Copyable>(
    _ body: (inout OutputSpan<Element>) throws(E) -> R
  ) throws(E) -> R {
    switch consume self {
    case .small(var s):
      self = .small(.init())

      defer {
        self = .small(s)
        s = .init()
      }

      let r = try s.edit(body)
      return r
    case .large(var l):
      self = .large(.init())

      defer {
        self = .large(l)
        l = .init()
      }

      let r = try l.edit(body)
      return r
    }
  }
}

#endif
