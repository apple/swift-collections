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

#if compiler(>=6.4) && UnstableContainersPreview

@_marker
public protocol BitwiseMovable: ~Copyable & ~Escapable {}

extension Bool: BitwiseMovable {}

extension Int8: BitwiseMovable {}
extension Int16: BitwiseMovable {}
extension Int32: BitwiseMovable {}
extension Int64: BitwiseMovable {}
extension Int: BitwiseMovable {}

extension UInt8: BitwiseMovable {}
extension UInt16: BitwiseMovable {}
extension UInt32: BitwiseMovable {}
extension UInt64: BitwiseMovable {}
extension UInt: BitwiseMovable {}

@available(SwiftStdlib 6.0, *)
extension Int128: BitwiseMovable {}

@available(SwiftStdlib 6.0, *)
extension UInt128: BitwiseMovable {}

extension UnsafePointer: BitwiseMovable where Pointee: ~Copyable {}
extension UnsafeMutablePointer: BitwiseMovable where Pointee: ~Copyable {}
extension UnsafeRawPointer: BitwiseMovable {}
extension UnsafeMutableRawPointer: BitwiseMovable {}
extension UnsafeBufferPointer: BitwiseMovable where Pointee: ~Copyable {}
extension UnsafeMutableBufferPointer: BitwiseMovable where Pointee: ~Copyable {}
extension UnsafeRawBufferPointer: BitwiseMovable {}
extension UnsafeMutableRawBufferPointer: BitwiseMovable {}

extension Array: BitwiseMovable {}
extension Dictionary: BitwiseMovable {}
extension Set: BitwiseMovable {}
extension String: BitwiseMovable {}

#endif