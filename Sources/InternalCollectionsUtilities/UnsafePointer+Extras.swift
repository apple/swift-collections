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

#if compiler(>=6.4)
import Builtin

extension UnsafePointer where Pointee: ~Copyable {
  // FIXME: Remove this once the standard `pointee` has a borrow accessor.
  @_alwaysEmitIntoClient
  @_transparent
  @unsafe
  package var _pointee: Pointee {
    @_unsafeSelfDependentResult
    borrow {
      Builtin.borrowAt(self._rawValue)
    }
  }
}

extension UnsafePointer where Pointee: ~Copyable {
  /// Hint to the CPU that the memory at this address will soon be read.
  /// This has no semantic effect; the pointer need not address
  /// initialized (or even valid) memory.
  @_alwaysEmitIntoClient
  @_transparent
  package func _prefetchForReading() {
    // Arguments: read access, high temporal locality, data cache.
    Builtin.int_prefetch_RawPointer(
      self._rawValue, Int32(0)._value, Int32(3)._value, Int32(1)._value)
  }
}
#endif

extension UnsafePointer where Pointee: ~Copyable {
  @_alwaysEmitIntoClient
  @_transparent
  package static func _dangling() -> Self {
    let align = MemoryLayout<Pointee>.alignment
    return unsafe Self(bitPattern: align).unsafelyUnwrapped
  }
}
