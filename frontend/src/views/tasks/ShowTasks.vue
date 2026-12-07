<template>
	<div
		v-cy="'showTasks'"
		class="is-max-width-desktop has-text-start"
	>
		<!-- Upcoming gets a real page header: the long "Tasks from … until …" sentence becomes a short
			heading, and the range moves onto the button that changes it. Home embeds this same
			component without dates (showAll) and keeps its small section title. -->
		<header
			v-if="!showAll"
			class="upcoming__header"
		>
			<h1 class="upcoming__title">
				{{ $t('navigation.upcoming') }}
			</h1>
			<div class="upcoming__controls">
				<DatepickerWithRange
					:model-value="{dateFrom: dateFrom ?? null, dateTo: dateTo ?? null}"
					@update:modelValue="setDate"
				>
					<template #trigger="{toggle}">
						<BaseButton
							class="upcoming__chip upcoming__range"
							@click.prevent.stop="toggle()"
						>
							<Icon :icon="['far', 'calendar-alt']" />
							<span>{{ rangeLabel }}</span>
							<Icon
								icon="chevron-down"
								class="upcoming__chevron"
							/>
						</BaseButton>
					</template>
				</DatepickerWithRange>
				<BaseButton
					class="upcoming__chip"
					:class="{'is-active': showOverdue}"
					:aria-pressed="showOverdue"
					@click="setShowOverdue(!showOverdue)"
				>
					{{ $t('task.detail.overdue') }}
				</BaseButton>
				<BaseButton
					class="upcoming__chip"
					:class="{'is-active': showNulls}"
					:aria-pressed="showNulls"
					@click="setShowNulls(!showNulls)"
				>
					{{ $t('task.show.noDueDate') }}
				</BaseButton>
			</div>
		</header>
		<h2
			v-else
			class="show-tasks__title"
		>
			{{ pageTitle }}
		</h2>
		<Message
			v-if="filteredLabels.length > 0"
			class="label-filter-info mbe-2"
		>
			<i18n-t
				keypath="task.show.filterByLabel"
				tag="span"
				class="filter-label-text"
			>
				<template #label>
					<XLabel
						v-for="label in filteredLabels"
						:key="label.id"
						:label="label"
					/>
				</template>
			</i18n-t>
			<BaseButton
				v-tooltip="$t('task.show.clearLabelFilter')"
				class="clear-filter-button"
				:aria-label="$t('task.show.clearLabelFilter')"
				@click="clearLabelFilter"
			>
				<Icon icon="times" />
			</BaseButton>
		</Message>
		<Message
			v-if="savedFilterIgnored"
			class="mbe-2"
		>
			{{ $t('task.show.savedFilterIgnored') }}
		</Message>
		<template v-if="!loading && (!tasks || tasks.length === 0) && showNothingToDo">
			<h3 class="has-text-centered mbs-6">
				{{ $t('task.show.noTasks') }}
			</h3>
			<LlamaCool class="llama-cool" />
		</template>

		<Card
			v-if="hasTasks && showAll"
			:padding="false"
			class="has-overflow"
			:has-content="false"
			:loading="loading"
		>
			<ul class="p-2 tasks">
				<li
					v-for="task in tasks"
					:key="task.id"
				>
					<SingleTaskInProject
						:show-project="true"
						:the-task="task"
						:can-mark-as-done="(projectList.projects[task.project_id]?.max_permission ?? 0) > PERMISSIONS.READ"
						@taskUpdated="updateTasks"
					/>
				</li>
			</ul>
		</Card>
		<!-- Upcoming is a plan for the coming days, so it reads by day: overdue first, then each day
			in order, then anything without a date. One long undivided list made "what is due when"
			something you had to work out from each row's chip. -->
		<div
			v-else-if="hasTasks"
			class="upcoming__groups loader-container"
			:class="{'is-loading': showLoading}"
		>
			<section
				v-for="group in taskGroups"
				:key="group.key"
				class="upcoming__group"
				:class="`upcoming__group--${group.kind}`"
			>
				<h2 class="upcoming__group-title">
					<span>{{ group.label }}</span>
					<span class="upcoming__group-count">{{ group.tasks.length }}</span>
				</h2>
				<Card
					:padding="false"
					class="has-overflow"
					:has-content="false"
				>
					<ul class="p-2 tasks">
						<li
							v-for="task in visibleTasks(group)"
							:key="task.id"
						>
							<SingleTaskInProject
								:show-project="true"
								:the-task="task"
								:can-mark-as-done="(projectList.projects[task.project_id]?.max_permission ?? 0) > PERMISSIONS.READ"
								@taskUpdated="updateTasks"
							/>
						</li>
					</ul>
					<BaseButton
						v-if="visibleTasks(group).length < group.tasks.length"
						class="upcoming__more"
						@click="showAllOverdue = true"
					>
						{{ $t('task.show.showMore', {count: group.tasks.length - visibleTasks(group).length}) }}
					</BaseButton>
				</Card>
			</section>
		</div>
		<div
			v-else
			:class="{ 'is-loading': showLoading}"
			class="spinner"
		/>
	</div>
</template>

<script setup lang="ts">
import {computed, ref, watch, watchEffect} from 'vue'
import {useRoute, useRouter} from 'vue-router'
import {useI18n} from 'vue-i18n'

import {setTitle} from '@/helpers/setTitle'

import BaseButton from '@/components/base/BaseButton.vue'
import Icon from '@/components/misc/Icon'
import Message from '@/components/misc/Message.vue'
import SingleTaskInProject from '@/components/tasks/partials/SingleTaskInProject.vue'
import DatepickerWithRange from '@/components/date/DatepickerWithRange.vue'
import XLabel from '@/components/tasks/partials/Label.vue'
import {DATE_RANGES} from '@/components/date/dateRanges'
import LlamaCool from '@/assets/llama-cool.svg?component'
import {useAuthStore} from '@/stores/auth'
import {useProjects} from '@/composables/useProjects'
import {useLabels} from '@/composables/useLabels'
import type {TaskFilterParams} from '@/client/queries/tasks'
import {useTasks} from '@/composables/useTasks'
import {useQuery} from '@tanstack/vue-query'
import {allTasksQuery} from '@/client/queries/tasks'
import {useDelayedLoading} from '@/composables/useDelayedLoading'
import type {TaskScope} from '@/client/queries/tasks'
import {PERMISSIONS} from '@/constants/permissions'
import {hasDueDate} from '@/helpers/task'
import type {TaskResponse} from '@/client/queries/tasks'
import {useGlobalNow} from '@/composables/useGlobalNow'

const props = withDefaults(defineProps<{
	dateFrom?: Date | string,
	dateTo?: Date | string,
	showNulls?: boolean,
	showOverdue?: boolean,
	labelIds?: string[],
}>(), {
	showNulls: false,
	showOverdue: false,
	dateFrom: undefined,
	dateTo: undefined,
	labelIds: undefined,
})

const emit = defineEmits<{
	'tasksLoaded': [loaded: true],
	'clearLabelFilter': [],
}>()

const authStore = useAuthStore()
const projectList = useProjects()
const {getLabelById} = useLabels()

const route = useRoute()
const router = useRouter()
const {t, locale} = useI18n({useScope: 'global'})
const {now} = useGlobalNow()

const showAll = computed(() => typeof props.dateFrom === 'undefined' || typeof props.dateTo === 'undefined')

const taskScope = ref<TaskScope | null>(null)
const canLoad = computed(() => authStore.authenticated && taskScope.value !== null)

// Home shows one page of current tasks. Upcoming loads every page: it is sorted oldest-due first,
// so with overdue tasks shown, a backlog of 50+ late tasks filled the single page and Today and the
// days after it never arrived. Its result is bounded by the range end, so fetching it all is fine.
const pageQuery = useTasks(
	() => taskScope.value ?? {},
	{enabled: () => canLoad.value && showAll.value},
)
const allQuery = useQuery(computed(() => ({
	...allTasksQuery(taskScope.value ?? {}),
	enabled: canLoad.value && !showAll.value,
})))
const tasks = computed<TaskResponse[]>(() => showAll.value
	? pageQuery.tasks.value
	: (allQuery.data.value ?? []))
const showNothingToDo = ref<boolean>(false)


setTimeout(() => showNothingToDo.value = true, 100)

const filteredLabels = computed(() => {
	if (!props.labelIds || props.labelIds.length === 0) {
		return []
	}
	return props.labelIds
		.map(id => getLabelById(Number(id)))
		.filter(label => label !== null && label !== undefined)
})

const savedFilterIgnored = computed(() => {
	return filteredLabels.value.length > 0
		&& filterIdUsedOnOverview.value
		&& typeof projectList.projects[filterIdUsedOnOverview.value] !== 'undefined'
})

// The tab title names the page; the range lives on the picker button.
const pageTitle = computed(() => showAll.value
	? t('task.show.titleCurrent')
	: t('navigation.upcoming'))

// The range as the picker button shows it: a preset's name, or short dates ("7 Dec to 14 Dec").
// Either end can be a Date or a date-math string such as "now+7d"; strings are shown as typed.
const rangeLabel = computed(() => {
	const preset = Object.entries(DATE_RANGES)
		.find(([, value]) => props.dateFrom === value[0] && props.dateTo === value[1])
		?.[0]
	if (typeof preset !== 'undefined') {
		return t(`input.datepickerRange.ranges.${preset}`)
	}
	const dayMonth = new Intl.DateTimeFormat(locale.value, {day: 'numeric', month: 'short'})
	// Two real dates use the locale's own compact range ("Dec 9 – 16", "9–16 Dec"), short enough
	// to keep all three chips on one row on a phone.
	if (props.dateFrom instanceof Date && props.dateTo instanceof Date) {
		return dayMonth.formatRange(props.dateFrom, props.dateTo)
	}
	const side = (value: Date | string | undefined) => value instanceof Date
		? dayMonth.format(value)
		: String(value)
	return t('input.datepickerRange.fromto', {from: side(props.dateFrom), to: side(props.dateTo)})
})

interface TaskGroup {
	key: string
	kind: 'overdue' | 'day' | 'nodate'
	label: string
	tasks: TaskResponse[]
}

// Groups follow the API's due-date order (sort_by due_date asc), so overdue comes first and the days
// arrive in order. "Overdue" means due before today: a task due at 9 today stays under Today with a
// red chip, the way it reads in the rest of the app. Undated tasks always go last, whichever end the
// database sorts nulls to.
const taskGroups = computed<TaskGroup[]>(() => {
	const startOfToday = new Date(now.value)
	startOfToday.setHours(0, 0, 0, 0)
	const startOfTomorrow = new Date(startOfToday)
	startOfTomorrow.setDate(startOfTomorrow.getDate() + 1)

	const groups = new Map<string, TaskGroup>()
	const undated: TaskResponse[] = []

	for (const task of tasks.value) {
		if (!hasDueDate(task.due_date)) {
			undated.push(task)
			continue
		}
		const day = new Date(task.due_date)
		day.setHours(0, 0, 0, 0)

		const group = day < startOfToday
			? {key: 'overdue', kind: 'overdue' as const, label: t('task.detail.overdue')}
			: {key: day.toISOString(), kind: 'day' as const, label: dayLabel(day, startOfToday, startOfTomorrow)}

		const existing = groups.get(group.key)
		if (existing) {
			existing.tasks.push(task)
		} else {
			groups.set(group.key, {...group, tasks: [task]})
		}
	}

	// Most recently missed first: those are the ones still worth doing, and the preview below shows
	// the top of the pile rather than chores from months ago.
	groups.get('overdue')?.tasks.reverse()

	const result = [...groups.values()]
	if (undated.length > 0) {
		result.push({key: 'nodate', kind: 'nodate', label: t('task.show.noDueDate'), tasks: undated})
	}
	return result
})

// A long backlog of late tasks would push Today off the first screen, so Overdue shows a few and
// a button reveals the rest.
const OVERDUE_PREVIEW = 5
const showAllOverdue = ref(false)

function visibleTasks(group: TaskGroup): TaskResponse[] {
	return group.kind === 'overdue' && !showAllOverdue.value
		? group.tasks.slice(0, OVERDUE_PREVIEW)
		: group.tasks
}

function dayLabel(day: Date, startOfToday: Date, startOfTomorrow: Date): string {
	if (day.getTime() === startOfToday.getTime()) {
		return t('input.datepickerRange.ranges.today')
	}
	if (day.getTime() === startOfTomorrow.getTime()) {
		return t('input.datepickerRange.ranges.tomorrow')
	}
	return day.toLocaleDateString(locale.value, {weekday: 'long', day: 'numeric', month: 'short'})
}

const hasTasks = computed(() => tasks.value && tasks.value.length > 0)
const userAuthenticated = computed(() => authStore.authenticated)
const loading = computed(() => showAll.value ? pageQuery.isFetching.value : allQuery.isFetching.value)
const showLoading = useDelayedLoading(loading)
const filterIdUsedOnOverview = computed(() => authStore.settings?.frontend_settings?.filter_id_used_on_overview)

interface dateStrings {
	dateFrom: Date | string | null,
	dateTo: Date | string | null,
}

function setDate(dates: dateStrings) {
	const from = dates.dateFrom ?? props.dateFrom
	const to = dates.dateTo ?? props.dateTo
	router.push({
		name: route.name as string,
		query: {
			from: from instanceof Date ? from.toISOString() : from,
			to: to instanceof Date ? to.toISOString() : to,
			showOverdue: props.showOverdue ? 'true' : 'false',
			showNulls: props.showNulls ? 'true' : 'false',
		},
	})
}

function setShowOverdue(show: boolean) {
	router.push({
		name: route.name as string,
		query: {
			...route.query,
			showOverdue: show ? 'true' : 'false',
		},
	})
}

function setShowNulls(show: boolean) {
	router.push({
		name: route.name as string,
		query: {
			...route.query,
			showNulls: show ? 'true' : 'false',
		},
	})
}

function clearLabelFilter() {
	emit('clearLabelFilter')
}

async function loadPendingTasks(from: Date|string|undefined, to: Date|string|undefined, filterId: number | null | undefined) {
	// FIXME: HACK! This should never happen.
	// Since this route is authentication only, users would get an error message if they access the page unauthenticated.
	// Since this component is mounted as the home page before unauthenticated users get redirected
	// to the login page, they will almost always see the error message.
	if (!userAuthenticated.value) {
		return
	}

	const params: TaskFilterParams = {
		sort_by: ['due_date', 'id'],
		order_by: ['asc', 'desc'],
		filter: 'done = false',
		filter_include_nulls: props.showNulls,
		q: '',
		expand: ['comment_count', 'is_unread'],
	}

	if (!showAll.value) {
		const rangeStart = from instanceof Date ? from.toISOString() : from
		const rangeEnd = to instanceof Date ? to.toISOString() : to

		// Overdue means due before now, not "drop the range start": a range that begins next week
		// with overdue shown must not pull in the rest of this week as well. The API accepts || and
		// parentheses, so the range keeps its lower bound and late tasks are OR-ed in.
		params.filter += props.showOverdue
			? ` && due_date < '${rangeEnd}' && (due_date > '${rangeStart}' || due_date < 'now')`
			: ` && due_date < '${rangeEnd}' && due_date > '${rangeStart}'`
	}

	// Add label filtering
	if (props.labelIds && props.labelIds.length > 0) {
		const labelFilter = `labels in ${props.labelIds.join(', ')}`
		params.filter += params.filter ? ` && ${labelFilter}` : labelFilter
	}

	let projectId = null
	if (showAll.value && filterId && typeof projectList.projects[filterId] !== 'undefined'
		&& (!props.labelIds || props.labelIds.length === 0)) {
		projectId = filterId
	}

	taskScope.value = {project: projectId, params: {...params, filter_timezone: authStore.settings.timezone}}
}

watch([pageQuery.data, allQuery.data], ([page, all]) => { if (page || all) emit('tasksLoaded', true) })

function updateTasks() { return showAll.value ? pageQuery.refetch() : allQuery.refetch() }

// Keep sidebar setting changes from reloading tasks.
watch(
	[
		() => props.dateFrom,
		() => props.dateTo,
		filterIdUsedOnOverview,
		() => props.showOverdue,
		() => props.showNulls,
		() => props.labelIds,
	],
	([from, to, filterId]) => loadPendingTasks(from, to, filterId),
	{immediate: true},
)
watchEffect(() => setTitle(pageTitle.value))
</script>

<style lang="scss" scoped>
.show-tasks__title {
	margin: 0 0 .75rem;
	font-size: 1rem;
}

// Rows on one card, split by hairlines, so the list scans as one block instead of floating lines.
.tasks {
	list-style: none;
	margin: 0;

	> li + li {
		border-block-start: 1px solid hsla(var(--grey-500-hsl), .12);
	}
}

// Same heading scale as the Projects page.
.upcoming__header {
	margin-block: .25rem 1.5rem;
}

.upcoming__title {
	margin: 0 0 .875rem;
	font-size: 1.75rem;
	letter-spacing: -0.02em;

	@media screen and (max-width: $tablet) {
		font-size: 1.375rem;
	}
}

// The range and the two filters sit in one quiet row of chips: the range is a raised white chip
// (it opens something), the filters are tinted toggles that turn blue when on. The old full-width
// blue button and two checkboxes took a third of a phone screen.
.upcoming__controls {
	display: flex;
	flex-wrap: wrap;
	gap: .5rem;
}

.upcoming__chip {
	display: inline-flex;
	align-items: center;
	gap: .4rem;
	min-block-size: 2.25rem;
	padding: 0 .875rem;
	border-radius: 999px;
	background: hsla(var(--grey-500-hsl), .1);
	color: var(--grey-700);
	font-size: .875rem;
	font-weight: 600;
	transition: background-color $transition, color $transition;

	@media (pointer: coarse) {
		min-block-size: 2.5rem;
	}

	// Tighter on phones so the range and both filters fit one row at 360px.
	@media screen and (max-width: $tablet) {
		padding-inline: .75rem;
	}

	&:hover {
		background: hsla(var(--grey-500-hsl), .18);
	}

	&.is-active {
		background: hsla(var(--primary-hsl), .14);
		color: var(--primary);
	}
}

.upcoming__range {
	background: var(--white);
	box-shadow: var(--surface-shadow-flat);
	color: var(--text-strong);

	&:hover {
		background: var(--white);
		box-shadow: var(--surface-shadow);
	}

	.icon {
		color: var(--grey-500);
	}
}

.upcoming__chevron {
	font-size: .65rem;
}

.upcoming__group + .upcoming__group {
	margin-block-start: 1.5rem;
}

.upcoming__group-title {
	display: flex;
	align-items: center;
	gap: .5rem;
	margin: 0 0 .5rem;
	padding-inline: .25rem;
	color: var(--text-strong);
	font-size: .9375rem;
}

.upcoming__group-count {
	min-inline-size: 1.375rem;
	padding: 0 .375rem;
	border-radius: 999px;
	background: hsla(var(--grey-500-hsl), .14);
	color: var(--grey-600);
	font-size: .75rem;
	font-weight: 600;
	line-height: 1.375rem;
	text-align: center;
}

.upcoming__group--overdue {
	.upcoming__group-title {
		color: var(--danger-text);
	}

	.upcoming__group-count {
		background: hsla(var(--danger-h), var(--danger-s), var(--danger-l), .14);
		color: var(--danger-text);
	}
}

.upcoming__more {
	display: block;
	inline-size: 100%;
	padding: .75rem 1rem;
	border-block-start: 1px solid hsla(var(--grey-500-hsl), .12);
	color: var(--primary);
	font-size: .875rem;
	font-weight: 600;
	text-align: start;

	&:hover {
		background: hsla(var(--grey-500-hsl), .06);
	}
}

.upcoming__group--nodate .upcoming__group-title {
	color: var(--grey-600);
}

.llama-cool {
	display: block;
	// The illustration is a garnish for the empty state; at its natural size it filled a phone screen.
	inline-size: min(14rem, 60%);
	block-size: auto;
	margin: 1.5rem auto 0;
}

.label-filter-info {
	margin-block-end: 1rem;
	
	.clear-filter-button {
		margin-inline-start: auto;
		padding: 0.25rem 0.5rem;
		
		&:hover {
			color: var(--danger);
		}
	}

	:deep(.message.info) {
		inline-size: 100%;
		display: flex;
		align-items: center;
		justify-content: center;
		gap: 0.5rem;
	}
}
</style>
