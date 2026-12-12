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

#if UnstableHashedContainers
#if compiler(<6.4)
@available(*, unavailable, message: "UniqueDictionary requires a Swift 6.4 toolchain")
public struct UniqueDictionary<
  Key: Hashable,
  Value: ~Copyable
>: ~Copyable {
  package init() {
    fatalError()
  }
}
#else
@available(SwiftStdlib 5.0, *)
@frozen
public struct UniqueDictionary<
  Key: Hashable & ~Copyable,
  Value: ~Copyable
>: ~Copyable {
  @usableFromInline
  package typealias _Bucket = _HTable.Bucket
  
  @_alwaysEmitIntoClient
  package var _storage: RigidDictionary<Key, Value>
  
  @_alwaysEmitIntoClient
  package init(_storage: consuming RigidDictionary<Key, Value>) {
    self._storage = _storage
  }
}

@available(SwiftStdlib 5.0, *)
extension UniqueDictionary: Sendable
where Key: Sendable & ~Copyable, Value: Sendable & ~Copyable {}

@available(SwiftStdlib 5.0, *)
extension UniqueDictionary where Key: ~Copyable, Value: ~Copyable {
  @inlinable
  @inline(__always)
  public var count: Int {
    _storage.count
  }
  
  @inlinable
  @inline(__always)
  public var capacity: Int {
    _storage.capacity
  }
  
  @inlinable
  @inline(__always)
  public var isEmpty: Bool {
    count == 0
  }
  
  @inlinable
  @inline(__always)
  public var isFull: Bool {
    count == capacity
  }
  
  @inlinable
  @inline(__always)
  public var freeCapacity: Int {
    _storage.freeCapacity
  }

  @_alwaysEmitIntoClient
  @_transparent
  public var _scale: UInt8 {
    _storage._scale
  }

  @_alwaysEmitIntoClient
  @_transparent
  public var _storageCapacity: Int {
    _storage._storageCapacity
  }
}

#endif
#endif
