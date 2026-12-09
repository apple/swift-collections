//===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Collections open source project
//
// Copyright (c) 2023 - 2026 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// SPDX-License-Identifier: Apache-2.0 WITH Swift-exception
//
//===----------------------------------------------------------------------===//

@available(SwiftStdlib 6.2, *)
extension BigString: Comparable {
  /// Returns a Boolean value indicating whether the first big string orders before
  /// the second.
  ///
  /// Big strings are ordered lexicographically by their characters: the result
  /// is the same as `left.lexicographicallyPrecedes(right)`. The first pair of
  /// characters that differ decides the order, using `Character`'s `<`
  /// operator, and a big string orders before any longer big string that starts
  /// with it.
  ///
  /// This can differ from `String`'s `<` operator, which compares the
  /// normalized contents of the whole string instead. For example, the
  /// characters `"\r"` and `"\r\n"` differ, and `"\r"` orders first, so
  /// `BigString("\ra") < BigString("\r\n")` is `true`, while `"\ra" < "\r\n"` is
  /// `false`.
  public static func < (left: Self, right: Self) -> Bool {
    // This deliberately compares `Character`s one by one rather than normalizing the whole
    // string: Unicode doesn't promise that normalization distributes over grapheme breaks
    // if the segmentation rules are tailored to local needs.
    if left.isIdentical(to: right) { return false }
    // FIXME: Even if we keep doing characterwise comparisons, we should skip over shared subtrees.
    var it1 = left.makeIterator()
    var it2 = right.makeIterator()
    while true {
      switch (it1.next(), it2.next()) {
      case (nil, nil): return false
      case (nil, .some): return true
      case (.some, nil): return false
      case let (a?, b?):
        if a == b { continue }
        return a < b
      }
    }
  }
}
