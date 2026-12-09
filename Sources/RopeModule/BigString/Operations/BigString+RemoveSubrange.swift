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
extension BigString {
  mutating func _removeSubrange(_ bounds: Range<Index>) {
    precondition(bounds.upperBound <= endIndex, "Index out of bounds")
    if bounds.isEmpty { return }
    // Removing text can join the characters on either side of the gap, so
    // the grapheme breaks in the suffix need to be resynchronized.
    var builder = _split(removing: bounds)
    self = builder.finalize()
  }
}

@available(SwiftStdlib 6.2, *)
extension BigString {
  mutating func removeCharacter(at i: Index) -> Character {
    let start = self.resolve(i, preferEnd: false)
    let (character, end) = self._character(at: start)
    self.removeSubrange(start ..< end)
    return character
  }

  mutating func removeUnicodeScalar(at i: Index) -> Unicode.Scalar {
    precondition(i < endIndex, "Index out of bounds")
    let start = _unicodeScalarIndex(roundingDown: i)
    let ropeIndex = start._rope!
    let chunkIndex = start._chunkIndex
    let chunk = unsafe _rope[ropeIndex]
    let scalar = chunk[scalar: chunkIndex]
    let next = chunk.scalarIndex(after: chunkIndex)
    let end = Index(baseUTF8Offset: start._utf8BaseOffset, _rope: ropeIndex, chunk: next)
    self.removeSubrange(start ..< end)
    return scalar
  }
}
