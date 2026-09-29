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
  /// Removes all elements from the array, optionally preserving its
  /// allocated capacity.
  ///
  /// - Complexity: O(*n*), where *n* is the original count of the array.
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func removeAll(keepingCapacity keepCapacity: Bool = false) {
    _mutate(
      small: { $0.removeAll() },
      large: { $0.removeAll(keepingCapacity: keepCapacity) }
    )
  }

  /// Removes and returns the last element of the array.
  ///
  /// The array must not be empty.
  ///
  /// - Returns: The last element of the original array.
  ///
  /// - Complexity: O(1)
  @available(SwiftStdlib 6.4, *)
  @discardableResult
  @export(implementation)
  public mutating func removeLast() -> Element {
    _mutate(
      small: { $0.removeLast() },
      large: { $0.removeLast() }
    )
  }

  /// Removes and discards the specified number of elements from the end of the
  /// array.
  ///
  /// Attempting to remove more elements than exist in the array triggers a
  /// runtime error.
  ///
  /// - Parameter k: The number of elements to remove from the array.
  ///   `k` must be greater than or equal to zero and must not exceed
  ///    the count of the array.
  ///
  /// - Complexity: O(`k`)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func removeLast(_ k: Int) {
    _mutate(
      small: { $0.removeLast(k) },
      large: { $0.removeLast(k) }
    )
  }

  /// Removes and returns the element at the specified position.
  ///
  /// All the elements following the specified position are moved to close the
  /// gap.
  ///
  /// - Parameter index: The position of the element to remove. `index` must be
  ///   a valid index of the array that is not equal to the end index.
  /// - Returns: The removed element.
  ///
  /// - Complexity: O(`self.count`)
  @available(SwiftStdlib 6.4, *)
  @discardableResult
  @export(implementation)
  public mutating func remove(at index: Int) -> Element {
    _mutate(
      small: { $0.remove(at: index) },
      large: { $0.remove(at: index) }
    )
  }

  /// Removes the specified subrange of elements from the array.
  ///
  /// All the elements following the specified subrange are moved to close the
  /// resulting gap.
  ///
  /// - Parameter bounds: The subrange of the array to remove. The bounds
  ///   of the range must be valid indices of the array.
  ///
  /// - Complexity: O(`self.count`)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func removeSubrange(_  bounds: Range<Int>) {
    _mutate(
      small: { $0.removeSubrange(bounds) },
      large: { $0.removeSubrange(bounds) }
    )
  }

  /// Removes the specified subrange of elements from the array.
  ///
  /// - Parameter bounds: The subrange of the array to remove. The bounds
  ///   of the range must be valid indices of the array.
  ///
  /// - Complexity: O(`self.count`)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func removeSubrange(_  bounds: some RangeExpression<Int>) {
    // FIXME: Remove this in favor of the RangeReplaceableContainer algorithm.
    let b = bounds.relative(to: indices)
    _mutate(
      small: { $0.removeSubrange(b) },
      large: { $0.removeSubrange(b) }
    )
  }
}

@available(SwiftStdlib 6.4, *)
extension SmallArray where Element: ~Copyable {
  /// Removes and returns the last element of the array, if there is one.
  ///
  /// - Returns: The last element of the array if the array is not empty;
  ///    otherwise, `nil`.
  ///
  /// - Complexity: O(1)
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public mutating func popLast() -> Element? {
    // FIXME: Remove this in favor of the RangeReplaceableContainer algorithm.
    _mutate(
      small: { $0.popLast() },
      large: { $0.popLast() }
    )
  }
}

#endif
