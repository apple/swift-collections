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

/// The core of a B-tree based String implementation.
@available(SwiftStdlib 6.2, *)
@safe
public struct BigString: Sendable {
  typealias _Rope = Rope<_Chunk>

  nonisolated(unsafe)
  var _rope: _Rope

  internal init(_rope: _Rope) {
    unsafe self._rope = _rope
  }
}
