//
//  AppListEntity.swift
//  Ebb
//

import AppIntents
import SwiftUI
import UIKit
import WidgetKit

struct AppListEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "App Widget"
    static let defaultQuery = AppListQuery()

    var id: UUID
    var name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct AppListQuery: EntityQuery {
    func entities(for identifiers: [UUID]) async throws -> [AppListEntity] {
        let lists = AppWidgetList.loadAll()
        return identifiers.compactMap { id in
            lists.first { $0.id == id }.map { AppListEntity(id: $0.id, name: $0.name) }
        }
    }

    func suggestedEntities() async throws -> [AppListEntity] {
        AppWidgetList.loadAll().map { AppListEntity(id: $0.id, name: $0.name) }
    }

    func defaultResult() async -> AppListEntity? {
        AppWidgetList.loadAll().first.map { AppListEntity(id: $0.id, name: $0.name) }
    }
}
