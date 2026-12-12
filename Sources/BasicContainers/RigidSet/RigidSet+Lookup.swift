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

#if compiler(>=6.4) && UnstableHashedContainers

#if !COLLECTIONS_SINGLE_MODULE
import InternalCollectionsUtilities
#endif

@available(SwiftStdlib 5.0, *)
extension RigidSet where Element: ~Copyable {
  @inlinable
  package borrowing func _find(
    _ item: borrowing Element
  ) -> (bucket: _Bucket?, hashValue: Int) {
    _find(item, prefetcher: { _ in })
  }

  /// Look up `item`, prefetching its ideal bucket. This speeds up successful
  /// lookups in large tables, but it slows down unsuccessful ones, so only use
  /// it in operations where the item is expected to be found.
  @inlinable
  package borrowing func _findPrefetching(
    _ item: borrowing Element
  ) -> (bucket: _Bucket?, hashValue: Int) {
    let storage = unsafe _memberBuf
    return _find(item, prefetcher: {
      unsafe UnsafePointer(storage._ptr(at: $0))._prefetchForReading()
    })
  }

  /// Look up `item`, calling `prefetcher` with its ideal bucket before
  /// probing begins. This can be used to start loading data associated with
  /// the item (the item itself, or its associated dictionary value) while we
  /// wait for the control bytes to arrive. (The item is most likely in its
  /// ideal bucket, but this does not guarantee that the bucket is occupied.)
  @inlinable
  @inline(__always)
  package borrowing func _find(
    _ item: borrowing Element,
    prefetcher: (_Bucket) -> Void
  ) -> (bucket: _Bucket?, hashValue: Int) {
    let storage = unsafe _memberBuf
    if _isSmall {
      let bucket = unsafe _table.find_Small { unsafe storage[$0] == item }
      return (bucket, 0)
    }
    let hashValue = _hashValue(for: item)
    prefetcher(unsafe _table.idealBucket(forHashValue: hashValue))
    let bucket = unsafe _table.find_Large(
      hashValue: hashValue,
      tester: { unsafe storage[$0] == item })
    return (bucket, hashValue)
  }
  
  @inlinable
  public borrowing func contains(_ item: borrowing Element) -> Bool {
    _findPrefetching(item).bucket != nil
  }
  
  @available(SwiftStdlib 6.4, *)
  @_alwaysEmitIntoClient
  @_lifetime(borrow self)
  package func _borrowValue(at bucket: _Bucket) -> Ref<Element> {
    assert(unsafe self._table.isOccupied(bucket))
    return unsafe Ref(unsafeAddress: self._memberPtr(at: bucket), borrowing: self)
  }
}

#endif
