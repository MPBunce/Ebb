//
//  FocusManager+Scheduling.swift
//  Ebb
//

import DeviceActivity
import FamilyControls
import Foundation
import ManagedSettings
import Observation
import UserNotifications
import WidgetKit

extension FocusManager {
    func scheduleNightly() {
        center.stopMonitoring([.nightly])
        ShieldController.deactivate(.nightly)
        guard nightlyEnabled, isAuthorized else { refresh(); return }
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: nightlyStart / 60, minute: nightlyStart % 60),
            intervalEnd: DateComponents(hour: nightlyEnd / 60, minute: nightlyEnd % 60),
            repeats: true
        )
        do {
            try center.startMonitoring(.nightly, during: schedule)
            // startMonitoring doesn't fire intervalDidStart if we're already inside the window.
            if Self.isWithinNightly(start: nightlyStart, end: nightlyEnd) {
                ShieldController.activate(.nightly)
            }
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't schedule wind-down. (\(error.localizedDescription))"
        }
        refresh()
    }
    func scheduleDailyLimit() {
        center.stopMonitoring([.daily])
        guard limitEnabled, isAuthorized, hasSelection else {
            ShieldController.deactivate(.dailyLimit)
            refresh()
            return
        }
        let schedule = DeviceActivitySchedule(
            intervalStart: DateComponents(hour: 0, minute: 0),
            intervalEnd: DateComponents(hour: 23, minute: 59),
            repeats: true
        )
        let event = DeviceActivityEvent(
            applications: selection.applicationTokens,
            categories: selection.categoryTokens,
            webDomains: selection.webDomainTokens,
            threshold: DateComponents(minute: limitMinutes)
        )
        do {
            try center.startMonitoring(.daily, during: schedule, events: [.dailyLimit: event])
            errorMessage = nil
        } catch {
            errorMessage = "Couldn't set the daily limit. (\(error.localizedDescription))"
        }
        refresh()
    }
    func scheduleWorkPeriods() {
        let existing = center.activities.filter { $0.rawValue.hasPrefix(WorkPeriod.activityPrefix) }
        center.stopMonitoring(existing)
        guard isAuthorized else { refresh(); return }
        for period in workPeriods where period.isEnabled && period.start != period.end {
            // One daily schedule per period; the monitor skips days that aren't selected.
            let schedule = DeviceActivitySchedule(
                intervalStart: DateComponents(hour: period.start / 60, minute: period.start % 60),
                intervalEnd: DateComponents(hour: period.end / 60, minute: period.end % 60),
                repeats: true
            )
            do {
                try center.startMonitoring(period.activityName, during: schedule)
                errorMessage = nil
            } catch {
                errorMessage = "Couldn't schedule \(period.name). (\(error.localizedDescription))"
            }
        }
        // startMonitoring doesn't fire intervalDidStart if a period is already underway.
        ShieldController.reconcileWorkPeriods()
        refresh()
    }
    /// Unblocks an app until it has been used for `minutes`, or until midnight.
    func grantAllowance(for token: ApplicationToken, minutes: Int) {
        let slot = ShieldController.nextAllowanceSlot()
        let activity = Allowance.activityName(slot: slot)
        center.stopMonitoring([activity])

        let now = Date.now
        let calendar = Calendar.current
        let midnight = calendar.startOfDay(for: now.addingTimeInterval(24 * 60 * 60))
        // DeviceActivity needs at least a 15-minute window.
        let end = max(midnight.addingTimeInterval(-60), now.addingTimeInterval(16 * 60))
        let parts: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        let schedule = DeviceActivitySchedule(
            intervalStart: calendar.dateComponents(parts, from: now),
            intervalEnd: calendar.dateComponents(parts, from: end),
            repeats: false
        )
        let event = DeviceActivityEvent(applications: [token], threshold: DateComponents(minute: minutes))

        ShieldController.addAllowance(Allowance(token: token, minutes: minutes, granted: now, slot: slot))
        do {
            try center.startMonitoring(activity, during: schedule, events: [.allowanceUsed: event])
            errorMessage = nil
        } catch {
            // Without a monitor the app would stay open all day, so block it again.
            ShieldController.endAllowance(slot: slot)
            errorMessage = "Couldn't start the timer for this app. (\(error.localizedDescription))"
        }
        refresh()
    }
}
