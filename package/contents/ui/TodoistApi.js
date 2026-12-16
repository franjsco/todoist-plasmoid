.pragma library

function taskFilter(upcoming, days) {
    if (!upcoming) {
        return "today | overdue"
    }
    if (days === 1) {
        return "today"
    }
    return "(today | due after: today) & due before: in " + days + " days"
}

function pagePath(resource, filter, cursor) {
    let path = resource === "projects" ? "/projects?limit=100"
        : "/tasks/filter?limit=100&query=" + encodeURIComponent(filter)
    if (cursor !== null) {
        path += "&cursor=" + encodeURIComponent(cursor)
    }
    return path
}

function parsePage(body) {
    const page = JSON.parse(body)
    if (!page || !Array.isArray(page.results)
        || (page.next_cursor !== null && (typeof page.next_cursor !== "string" || !page.next_cursor))
        || page.results.some(item => !item || typeof item.id !== "string" || !item.id)) {
        throw new Error("Invalid Todoist page")
    }
    return page
}

function calendarDate(value) {
    if (typeof value !== "string" || !value) {
        return null
    }
    const isoDate = /^\d{4}-\d{2}-\d{2}$/.test(value) ? value + "T00:00:00" : value.replace(/(\.\d{3})\d+/, "$1")
    const date = new Date(isoDate)
    return Number.isNaN(date.getTime()) ? null : date
}

function dateLabel(value, date, period, relativeLabels) {
    if (!date) {
        return ""
    }
    const label = relativeLabels[period]
        || Qt.formatDate(date, "dd") + " " + Qt.locale().monthName(date.getMonth()).slice(0, 3)
    return value.length === 10 ? label : label + " · " + Qt.formatTime(date)
}

function localDay(date) {
    return new Date(date.getFullYear(), date.getMonth(), date.getDate())
}

function datePeriod(date, now) {
    if (!date) {
        return ""
    }
    const day = localDay(date).getTime()
    const today = localDay(now)
    if (day === today.getTime()) {
        return "today"
    }
    today.setDate(today.getDate() + 1)
    if (day === today.getTime()) {
        return "tomorrow"
    }
    return date.getFullYear() === now.getFullYear() && date.getMonth() === now.getMonth()
        ? "currentMonth" : "otherMonth"
}

function taskRow(task, projectNames, now, relativeLabels) {
    const due = task.due?.date
    const deadline = task.deadline?.date
    const dueDate = calendarDate(due)
    const deadlineDate = calendarDate(deadline)
    const scheduledDate = dueDate || deadlineDate
    const scheduledValue = dueDate ? due : deadline
    const duePeriod = datePeriod(dueDate, now)
    const deadlinePeriod = datePeriod(deadlineDate, now)
    return {
        taskId: task.id,
        title: task.content,
        projectName: projectNames.get(task.project_id) || "",
        dueLabel: dateLabel(due, dueDate, duePeriod, relativeLabels),
        duePeriod: duePeriod,
        recurring: task.due?.is_recurring === true,
        sortDay: scheduledDate ? localDay(scheduledDate).getTime() : Number.MAX_VALUE,
        sortTime: scheduledDate && scheduledValue.length > 10 ? scheduledDate.getTime() : Number.MAX_VALUE,
        deadlineLabel: dateLabel(deadline, deadlineDate, deadlinePeriod, relativeLabels),
        deadlinePeriod: deadlinePeriod,
        labels: (task.labels || []).map(label => ({ labelName: label }))
    }
}

function retryDelay(header, body, now) {
    if (header) {
        const delay = /^\d+$/.test(header) ? Number(header) * 1000 : Date.parse(header) - now
        if (Number.isFinite(delay)) {
            return Math.max(1000, delay)
        }
    }
    try {
        const seconds = JSON.parse(body).error_extra?.retry_after
        if (Number.isFinite(seconds)) {
            return Math.max(1000, seconds * 1000)
        }
    } catch (error) {
        // A rate-limit response can have an empty body.
    }
    return 30000
}
