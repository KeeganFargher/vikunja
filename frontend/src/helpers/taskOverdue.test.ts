import {describe, expect, it} from 'vitest'
import {hasDueDate, isTaskOverdue} from '@/helpers/task'

const now = new Date('2026-12-07T12:00:00Z')

describe('hasDueDate', () => {
	it('treats null, missing and the API zero time as no date', () => {
		expect(hasDueDate(null)).toBe(false)
		expect(hasDueDate(undefined)).toBe(false)
		expect(hasDueDate('0001-01-01T00:00:00Z')).toBe(false)
	})

	it('accepts a real date', () => {
		expect(hasDueDate('2026-12-08T09:00:00Z')).toBe(true)
	})
})

describe('isTaskOverdue', () => {
	it('is overdue once the due time has passed on an open task', () => {
		expect(isTaskOverdue({done: false, due_date: '2026-12-07T11:59:00Z'}, now)).toBe(true)
	})

	it('is not overdue before the due time', () => {
		expect(isTaskOverdue({done: false, due_date: '2026-12-07T12:01:00Z'}, now)).toBe(false)
	})

	it('never marks a done task overdue', () => {
		expect(isTaskOverdue({done: true, due_date: '2026-12-01T00:00:00Z'}, now)).toBe(false)
	})

	it('never marks a task without a due date overdue', () => {
		expect(isTaskOverdue({done: false, due_date: '0001-01-01T00:00:00Z'}, now)).toBe(false)
		expect(isTaskOverdue({done: false, due_date: null}, now)).toBe(false)
	})
})
