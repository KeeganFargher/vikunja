import type {Locator, Page} from '@playwright/test'

/**
 * A chip under the task's properties that adds one (Due Date, Labels, Attachments, ...).
 * The less common ones wait behind "More", so press it first when the chip isn't shown yet.
 */
export async function propertyChip(page: Page, label: string): Promise<Locator> {
	const chips = page.locator('.task-view .property-add')
	await chips.waitFor({state: 'attached'})

	const chip = chips.locator('.property-add__chip').filter({hasText: label})
	const more = chips.locator('.property-add__chip.is-more')
	if (!await chip.isVisible() && await more.isVisible()) {
		await more.click()
	}
	return chip
}
