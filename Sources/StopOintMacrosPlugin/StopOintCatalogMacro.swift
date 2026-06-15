//
//  StopOintCatalogMacro.swift
//  StopOintMacrosPlugin
//
//  Created by Goksu Bayram on 10.06.2026.
//

import SwiftCompilerPlugin
import SwiftDiagnostics
import SwiftSyntax
import SwiftSyntaxBuilder
import SwiftSyntaxMacros

public struct StopOintCatalogMacro: ExtensionMacro {
    public static func expansion(
        of node: AttributeSyntax,
        attachedTo declaration: some DeclGroupSyntax,
        providingExtensionsOf type: some TypeSyntaxProtocol,
        conformingTo _: [TypeSyntax],
        in _: some MacroExpansionContext
    ) throws -> [ExtensionDeclSyntax] {
        guard let enumDecl = declaration.as(EnumDeclSyntax.self) else {
            throw StopOintMacroError.notAnEnum
        }

        let displayName = try extractDisplayName(from: node)
        let enumName = enumDecl.name.text
        let sampleExpressions = try enumDecl.memberBlock.members
            .compactMap { $0.decl.as(EnumCaseDeclSyntax.self) }
            .flatMap(\.elements)
            .map { element in
                try buildCaseExpression(
                    caseName: element.name.text,
                    parameters: Array(element.parameterClause?.parameters ?? [])
                )
            }

        let samplesList = sampleExpressions.joined(separator: ",\n            ")

        return try [
            ExtensionDeclSyntax(
                """
                extension \(raw: enumName): StopOintCatalogProvider {
                    static var endpointDisplayName: String { \(literal: displayName) }

                    static var endpointSamples: [\(raw: enumName)] {
                        [
                            \(raw: samplesList)
                        ]
                    }
                }
                """
            ),
        ]
    }

    private static func extractDisplayName(from node: AttributeSyntax) throws -> String {
        guard let arguments = node.arguments?.as(LabeledExprListSyntax.self),
              let firstArgument = arguments.first
        else {
            throw StopOintMacroError.missingDisplayName
        }

        guard let literal = firstArgument.expression.as(StringLiteralExprSyntax.self) else {
            throw StopOintMacroError.invalidDisplayName
        }

        var displayName = ""
        for segment in literal.segments {
            guard case let .stringSegment(stringSegment) = segment else {
                throw StopOintMacroError.invalidDisplayName
            }
            displayName += stringSegment.content.text
        }

        guard !displayName.isEmpty else {
            throw StopOintMacroError.invalidDisplayName
        }

        return displayName
    }

    private static func buildCaseExpression(
        caseName: String,
        parameters: [EnumCaseParameterSyntax]
    ) throws -> String {
        guard !parameters.isEmpty else {
            return ".\(caseName)"
        }

        let arguments = try parameters.map { parameter in
            let label = parameterLabel(for: parameter)
            let typeName = parameter.type.trimmedDescription
            let value = placeholderExpression(for: typeName)

            if let label {
                return "\(label): \(value)"
            }
            return value
        }

        return ".\(caseName)(\(arguments.joined(separator: ", ")))"
    }

    private static func parameterLabel(for parameter: EnumCaseParameterSyntax) -> String? {
        if let firstName = parameter.firstName?.text, firstName != "_" {
            return firstName
        }

        if let secondName = parameter.secondName?.text {
            return secondName
        }

        return nil
    }

    private static func placeholderExpression(for typeName: String) -> String {
        let trimmed = typeName.trimmingCharacters(in: .whitespacesAndNewlines)

        switch trimmed {
        case "String":
            return "\"\""
        case "Int", "Int32", "Int64", "UInt", "UInt32", "UInt64":
            return "0"
        case "Bool":
            return "false"
        case "Double", "Float", "CGFloat":
            return "0"
        case "URL":
            return "URL(fileURLWithPath: \"/\")"
        case "UUID":
            return "UUID()"
        case let optionalType where optionalType.hasSuffix("?"):
            return "nil"
        case let arrayType where arrayType.hasPrefix("[") && arrayType.hasSuffix("]"):
            return "[]"
        default:
            return "\(trimmed).stopointSample"
        }
    }
}

enum StopOintMacroError: Error, CustomStringConvertible {
    case notAnEnum
    case missingDisplayName
    case invalidDisplayName

    var description: String {
        switch self {
        case .notAnEnum:
            "@StopOintCatalog can only be applied to enums."
        case .missingDisplayName:
            "@StopOintCatalog requires a display name argument, e.g. @StopOintCatalog(\"EFB Home\")."
        case .invalidDisplayName:
            "@StopOintCatalog display name must be a string literal."
        }
    }
}

@main
struct StopOintMacrosPlugin: CompilerPlugin {
    let providingMacros: [Macro.Type] = [
        StopOintCatalogMacro.self,
    ]
}

private extension TypeSyntax {
    var trimmedDescription: String {
        description.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
