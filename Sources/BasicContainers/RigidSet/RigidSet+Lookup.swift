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
  
  /// Returns a Boolean value that indicates whether the given element exists
  /// in the set.
  ///
  /// This example uses the `contains(_:)` method to test whether an integer is
  /// a member of a set of prime numbers.
  ///
  ///     let primes = RigidSet(copying: [2, 3, 5, 7])
  ///     let x = 5
  ///     if primes.contains(x) {
  ///         print("\(x) is prime!")
  ///     } else {
  ///         print("\(x). Not prime.")
  ///     }
  ///     // Prints "5 is prime!"
  ///
  /// - Parameter item: An element to look for in the set.
  /// - Returns: `true` if `item` exists in the set; otherwise, `false`.
  ///
  /// - Complexity: O(1)
  @inlinable
  public borrowing func contains(_ item: borrowing Element) -> Bool {
    _findPrefetching(item).bucket != nil
  }
  
  /// Returns a reference to the given element in the set if it exists.
  ///
  /// This is particularly useful when the equality and hash function of a type
  /// is only based on a partial set of properties, such as an ID. The example
  /// uses `get` with just an employee ID to get a reference to the full
  /// employee value stored in the set.
  ///
  ///     let employees = RigidSet(...)
  ///     let employeeZero = Employee(id: 0)
  ///     if let ref = employees.get(employeeZero) {
  ///       print(ref.value) // Employee(id: 0, name: "Alex", age: 25)
  ///     }
  ///
  /// - Parameter item: An element to look for in the set.
  /// - Returns: A reference to the element if `item` exists in the set;
  ///            otherwise, `nil`.
  ///
  /// - Complexity: O(1)
  @available(SwiftStdlib 6.4, *)
  @inlinable
  @_lifetime(borrow self)
  public borrowing func get(_ item: borrowing Element) -> Ref<Element>? {
    guard let bucket = _find(item).bucket else {
      return nil
    }
    
    return Ref(unsafeAddress: _memberPtr(at: bucket), borrowing: self)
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
