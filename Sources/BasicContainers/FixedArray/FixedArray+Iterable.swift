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
import SpanPreview
#endif

#if compiler(>=6.4) && UnstableContainersPreview

@available(SwiftStdlib 6.4, *)
extension FixedArray where Element: ~Copyable {
  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  public var underestimatedCount: Int {
    count
  }
}

@available(SwiftStdlib 6.4, *)
extension FixedArray: Iterable where Element: ~Copyable {
  @available(SwiftStdlib 6.4, *)
  public typealias BorrowingIterator = Span<Element>.BorrowingIterator

  @available(SwiftStdlib 6.4, *)
  @export(implementation)
  @_transparent
  public func makeBorrowingIterator() -> BorrowingIterator {
    span._makeBorrowingIterator(from: 0, to: count)
  }
}

#endif
