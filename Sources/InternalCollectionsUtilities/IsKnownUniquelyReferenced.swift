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

/// Returns a Boolean value indicating whether the given existential object
/// is known to have a single strong reference.
///
/// Use this instead of calling `isKnownUniquelyReferenced` directly on an
/// `AnyObject` value. In Swift 6 language mode, the compiler implicitly opens
/// the existential by copying it into a temporary, so the standard function
/// always returns false in unoptimized builds. (rdar://194642111)
///
/// - Complexity: O(1)
@inlinable @inline(__always)
package func _isKnownUniquelyReferenced(_ object: inout AnyObject) -> Bool {
  // Binding the generic parameter to `AnyObject` explicitly prevents
  // implicit existential opening.
  let check: (inout AnyObject) -> Bool = isKnownUniquelyReferenced
  return check(&object)
}
