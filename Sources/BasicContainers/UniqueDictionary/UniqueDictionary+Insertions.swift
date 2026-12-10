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

@available(SwiftStdlib 5.0, *)
extension UniqueDictionary where Key: ~Copyable, Value: ~Copyable {
  @inlinable
  @discardableResult
  public mutating func insertValue(
    _ value: consuming Value,
    forKey key: consuming Key
  ) -> Value? {
    var (bucket, hashValue) = _storage._find(key)
    if bucket != nil {
      return value
    }
    if _ensureFreeCapacity(1), !_storage._isSmall {
      hashValue = _storage._keys._hashValue(for: key)
    }
    unsafe _storage._insertNew(key, hashValue: hashValue, value)
    return nil
  }
  
  @inlinable
  @discardableResult
  public mutating func updateValue(
    _ value: consuming Value,
    forKey key: consuming Key
  ) -> Value? {
    var (bucket, hashValue) = _storage._findPrefetching(key)
    if let bucket {
      return unsafe exchange(&_storage._valuePtr(at: bucket).pointee, with: value)
    }
    if _ensureFreeCapacity(1), !_storage._isSmall {
      hashValue = _storage._keys._hashValue(for: key)
    }
    unsafe _storage._insertNew(key, hashValue: hashValue, value)
    return nil
  }

  @available(SwiftStdlib 6.4, *)
  @inlinable
  @discardableResult
  @_lifetime(&self)
  public mutating func memoizedValue<E: Error>(
    forKey key: consuming Key,
    _ body: (borrowing Key) throws(E) -> Value
  ) throws(E) -> Ref<Value> {
    let r = _storage._findPrefetching(key)
    let bucket: _Bucket
    if let b = r.bucket {
      bucket = b
    } else {
      let value = try body(key)
      var hashValue = r.hashValue
      if _ensureFreeCapacity(1), !_storage._isSmall {
        hashValue = _storage._keys._hashValue(for: key)
      }
      bucket = unsafe _storage._insertNew(key, hashValue: hashValue, value)
    }
    return _storage._borrowValue(at: bucket)
  }
  
  @inlinable
  @discardableResult
  public mutating func updateValue<E: Error, R: ~Copyable>(
    forKey key: consuming Key,
    with updater: (inout Value?) throws(E) -> R
  ) throws(E) -> R {
    var bucket: _Bucket?
    var value: Value?
    
    let r = _storage._findPrefetching(key)
    bucket = r.bucket
    if let bucket {
      value = unsafe _storage._valuePtr(at: bucket).move()
    }
    
    var key: Key? = key // To work around inability to consume key in deinit
    defer {
      if let bucket {
        if let value = value.take() { // Simple update
          unsafe _storage._valuePtr(at: bucket).initialize(to: value)
        } else { // Removal
          // The value has already been moved out of its slot above.
          unsafe _removeEntry(withMovedValueAt: bucket)
        }
      } else if let value = value.take() {
        // Insertion.
        let key = key.take()!
        var hashValue = r.hashValue
        if _ensureFreeCapacity(1), !_storage._isSmall {
          hashValue = _storage._keys._hashValue(for: key)
        }
        unsafe _storage._insertNew(key, hashValue: hashValue, value)
      }
    }
    
    return try updater(&value)
  }
  
}
#endif
