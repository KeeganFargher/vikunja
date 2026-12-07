<template>
	<ProjectWrapper
		class="project-table"
		:is-loading-project="isLoadingProject"
		:project-id="projectId"
		:view-id
	>
		<template #header>
			<div class="filter-container">
				<Popup
					placement="bottom-start"
					:anchor="columnsTriggerEl"
				>
					<template #trigger="{toggle}">
						<XButton
							ref="columnsTrigger"
							icon="th"
							variant="secondary"
							class="mie-2"
							@click.prevent.stop="toggle()"
						>
							{{ $t('project.table.columns') }}
						</XButton>
					</template>
					<template #content="{isOpen}">
						<Card
							class="columns-filter"
							:class="{'is-open': isOpen}"
						>
							<FancyCheckbox v-model="activeColumns.index">
								#
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.done">
								{{ $t('task.attributes.done') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.project">
								{{ $t('task.attributes.project') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.title">
								{{ $t('task.attributes.title') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.priority">
								{{ $t('task.attributes.priority') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.labels">
								{{ $t('task.attributes.labels') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.assignees">
								{{ $t('task.attributes.assignees') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.commentCount">
								{{ $t('task.attributes.commentCount') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.dueDate">
								{{ $t('task.attributes.dueDate') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.startDate">
								{{ $t('task.attributes.startDate') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.endDate">
								{{ $t('task.attributes.endDate') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.percentDone">
								{{ $t('task.attributes.percentDone') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.doneAt">
								{{ $t('task.attributes.doneAt') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.created">
								{{ $t('task.attributes.created') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.updated">
								{{ $t('task.attributes.updated') }}
							</FancyCheckbox>
							<FancyCheckbox v-model="activeColumns.createdBy">
								{{ $t('task.attributes.createdBy') }}
							</FancyCheckbox>
						</Card>
					</template>
				</Popup>
				<FilterPopup
					v-if="!isSavedFilterProject({id: projectId})"
					v-model="params"
					:view-id="viewId"
					:project-id="projectId"
					@update:modelValue="taskList.loadTasks()"
				/>
			</div>
		</template>

		<template #default>
			<div
				:class="{'is-loading': loading}"
				class="loader-container"
			>
				<Card
					:padding="false"
					:has-content="false"
				>
					<div class="has-horizontal-overflow">
						<table class="table has-actions is-hoverable is-fullwidth mbe-0">
							<thead>
								<tr>
									<th
										v-if="activeColumns.index"
										:aria-sort="ariaSort('index')"
									>
										#
										<Sort
											:order="sortBy.index"
											label="#"
											@click="sort('index', $event)"
										/>
									</th>
									<th
										v-if="activeColumns.done"
										:aria-sort="ariaSort('done')"
									>
										{{ $t('task.attributes.done') }}
										<Sort
											:order="sortBy.done"
											:label="$t('task.attributes.done')"
											@click="sort('done', $event)"
										/>
									</th>
									<th v-if="activeColumns.project">
										{{ $t('task.attributes.project') }}
									</th>
									<th
										v-if="activeColumns.title"
										class="table-view__title"
										:aria-sort="ariaSort('title')"
									>
										{{ $t('task.attributes.title') }}
										<Sort
											:order="sortBy.title"
											:label="$t('task.attributes.title')"
											@click="sort('title', $event)"
										/>
									</th>
									<th
										v-if="activeColumns.priority"
										:aria-sort="ariaSort('priority')"
									>
										{{ $t('task.attributes.priority') }}
										<Sort
											:order="sortBy.priority"
											:label="$t('task.attributes.priority')"
											@click="sort('priority', $event)"
										/>
									</th>
									<th v-if="activeColumns.labels">
										{{ $t('task.attributes.labels') }}
									</th>
									<th v-if="activeColumns.assignees">
										{{ $t('task.attributes.assignees') }}
									</th>
									<th
										v-if="activeColumns.dueDate"
										:aria-sort="ariaSort('due_date')"
									>
										{{ $t('task.attributes.dueDate') }}
										<Sort
											:order="sortBy.due_date"
											:label="$t('task.attributes.dueDate')"
											@click="sort('due_date', $event)"
										/>
									</th>
									<th v-if="activeColumns.commentCount">
										{{ $t('task.attributes.commentCount') }}
									</th>
									<th
										v-if="activeColumns.startDate"
										:aria-sort="ariaSort('start_date')"
									>
										{{ $t('task.attributes.startDate') }}
										<Sort
											:order="sortBy.start_date"
											:label="$t('task.attributes.startDate')"
											@click="sort('start_date', $event)"
										/>
									</th>
									<th
										v-if="activeColumns.endDate"
										:aria-sort="ariaSort('end_date')"
									>
										{{ $t('task.attributes.endDate') }}
										<Sort
											:order="sortBy.end_date"
											:label="$t('task.attributes.endDate')"
											@click="sort('end_date', $event)"
										/>
									</th>
									<th
										v-if="activeColumns.percentDone"
										:aria-sort="ariaSort('percent_done')"
									>
										{{ $t('task.attributes.percentDone') }}
										<Sort
											:order="sortBy.percent_done"
											:label="$t('task.attributes.percentDone')"
											@click="sort('percent_done', $event)"
										/>
									</th>
									<th
										v-if="activeColumns.doneAt"
										:aria-sort="ariaSort('done_at')"
									>
										{{ $t('task.attributes.doneAt') }}
										<Sort
											:order="sortBy.done_at"
											:label="$t('task.attributes.doneAt')"
											@click="sort('done_at', $event)"
										/>
									</th>
									<th
										v-if="activeColumns.created"
										:aria-sort="ariaSort('created')"
									>
										{{ $t('task.attributes.created') }}
										<Sort
											:order="sortBy.created"
											:label="$t('task.attributes.created')"
											@click="sort('created', $event)"
										/>
									</th>
									<th
										v-if="activeColumns.updated"
										:aria-sort="ariaSort('updated')"
									>
										{{ $t('task.attributes.updated') }}
										<Sort
											:order="sortBy.updated"
											:label="$t('task.attributes.updated')"
											@click="sort('updated', $event)"
										/>
									</th>
									<th v-if="activeColumns.createdBy">
										{{ $t('task.attributes.createdBy') }}
									</th>
								</tr>
							</thead>
							<tbody>
								<tr
									v-for="t in tasks"
									:key="t.id"
									:class="{'is-done': t.done}"
								>
									<td
										v-if="activeColumns.index"
										class="table-view__index"
									>
										<RouterLink :to="taskDetailRoutes[t.id]">
											{{ getTaskIdentifier(t) }}
										</RouterLink>
									</td>
									<td v-if="activeColumns.done">
										<Done
											:is-done="t.done"
											variant="small"
										/>
									</td>
									<td
										v-if="activeColumns.project"
										class="table-view__project"
									>
										<RouterLink
											v-if="projectList.projects[t.project_id]"
											:to="{ name: 'project.index', params: { projectId: t.project_id } }"
										>
											{{ projectList.projects[t.project_id].title }}
										</RouterLink>
									</td>
									<td
										v-if="activeColumns.title"
										class="table-view__title"
									>
										<TaskGlanceTooltip :task="t">
											<RouterLink :to="taskDetailRoutes[t.id]">
												{{ t.title }}
											</RouterLink>
										</TaskGlanceTooltip>
									</td>
									<td v-if="activeColumns.priority">
										<PriorityLabel
											:priority="t.priority"
											:show-all="true"
										/>
									</td>
									<td
										v-if="activeColumns.labels"
										class="table-view__labels"
									>
										<Labels :labels="t.labels" />
									</td>
									<td v-if="activeColumns.assignees">
										<AssigneeList
											v-if="t.assignees.length > 0"
											:assignees="t.assignees"
											:avatar-size="28"
											class="mis-1"
											:inline="true"
										/>
									</td>
									<DateTableCell
										v-if="activeColumns.dueDate"
										:date="t.due_date"
										:class="{'is-overdue': isTaskOverdue(t, now)}"
									/>
									<td v-if="activeColumns.commentCount">
										<CommentCount :task="t" />
									</td>
									<DateTableCell
										v-if="activeColumns.startDate"
										:date="t.start_date"
									/>
									<DateTableCell
										v-if="activeColumns.endDate"
										:date="t.end_date"
									/>
									<td v-if="activeColumns.percentDone">
										<span class="table-view__percent">
											<span
												class="table-view__percent-bar"
												aria-hidden="true"
											>
												<span :style="{inlineSize: `${Math.round(t.percent_done * 100)}%`}" />
											</span>
											<!-- Rounded because percent_done * 100 is float maths: 0.29 shows as 28.999999999999996. -->
											{{ Math.round(t.percent_done * 100) }}%
										</span>
									</td>
									<DateTableCell
										v-if="activeColumns.doneAt"
										:date="t.done_at"
									/>
									<DateTableCell
										v-if="activeColumns.created"
										:date="t.created"
									/>
									<DateTableCell
										v-if="activeColumns.updated"
										:date="t.updated"
									/>
									<td v-if="activeColumns.createdBy">
										<User
											:avatar-size="27"
											:show-username="false"
											:user="t.created_by ?? {}"
										/>
									</td>
								</tr>
							</tbody>
						</table>
					</div>

					<AddTask
						v-if="canWrite"
						class="table-view__add-task d-print-none"
						:autofocus="false"
					/>

					<Pagination
						:total-pages="totalPages"
						:current-page="currentPage"
					/>
				</Card>
			</div>
		</template>
	</ProjectWrapper>
</template>

<script setup lang="ts">
import {computed, ref, type ComponentPublicInstance, type Ref, watch} from 'vue'

import {useStorage} from '@vueuse/core'

import ProjectWrapper from '@/components/project/ProjectWrapper.vue'
import Done from '@/components/misc/Done.vue'
import User from '@/components/misc/User.vue'
import PriorityLabel from '@/components/tasks/partials/PriorityLabel.vue'
import Labels from '@/components/tasks/partials/Labels.vue'
import TaskGlanceTooltip from '@/components/tasks/partials/TaskGlanceTooltip.vue'
import DateTableCell from '@/components/tasks/partials/DateTableCell.vue'
import CommentCount from '@/components/tasks/partials/CommentCount.vue'
import FancyCheckbox from '@/components/input/FancyCheckbox.vue'
import Sort from '@/components/tasks/partials/Sort.vue'
import FilterPopup from '@/components/project/partials/FilterPopup.vue'
import Pagination from '@/components/misc/Pagination.vue'
import Popup from '@/components/misc/Popup.vue'
import AddTask from '@/components/tasks/AddTask.vue'

import type {SortBy} from '@/composables/useTaskList'
import {useTaskList} from '@/composables/useTaskList'
import type {TaskResponse} from '@/client/queries/tasks'
import {useTableSort} from '@/composables/useTableSort'
import {useDelayedLoading} from '@/composables/useDelayedLoading'
import AssigneeList from '@/components/tasks/partials/AssigneeList.vue'
import {getTaskIdentifier, isTaskOverdue} from '@/helpers/task'
import {useGlobalNow} from '@/composables/useGlobalNow'
import { camelCase } from 'change-case'
import {isSavedFilterProject} from '@/client/queries/projects'
import {useProjects} from '@/composables/useProjects'
import {useCurrentProject} from '@/composables/useCurrentProject'
import {PERMISSIONS as Permissions} from '@/constants/permissions'

const props = defineProps<{
	isLoadingProject: boolean,
	projectId: number,
	viewId: number,
}>()

const projectList = useProjects()
const {currentProject: project} = useCurrentProject()
const {now} = useGlobalNow()

const canWrite = computed(() => typeof project.value?.max_permission === 'number' &&
	project.value.max_permission > Permissions.READ &&
	project.value.id > 0 &&
	!project.value.is_archived)

const columnsTrigger = ref<ComponentPublicInstance | null>(null)
const columnsTriggerEl = computed<HTMLElement | null>(() => (columnsTrigger.value?.$el as HTMLElement) ?? null)

const ACTIVE_COLUMNS_DEFAULT = {
	index: true,
	done: true,
	project: false,
	title: true,
	priority: false,
	labels: true,
	assignees: true,
	dueDate: true,
	startDate: false,
	endDate: false,
	percentDone: false,
	created: false,
	updated: false,
	createdBy: false,
	doneAt: false,
	commentCount: false,
}

const SORT_BY_DEFAULT: SortBy = {
	index: 'desc',
}

const activeColumns = useStorage('tableViewColumns', {...ACTIVE_COLUMNS_DEFAULT})
const sortBy = useStorage<SortBy>('tableViewSortBy', {...SORT_BY_DEFAULT})

const taskList = useTaskList(
	() => props.projectId, 
	() => props.viewId, 
	sortBy.value,
	() => ['comment_count', 'is_unread'],
)

const {
	params,
	totalPages,
	currentPage,
	sortByParam,
} = taskList
const loading = useDelayedLoading(taskList.loading)
const tasks: Ref<TaskResponse[]> = taskList.tasks

watch(
	() => activeColumns.value,
	() => setActiveColumnsSortParam(),
	{deep: true},
)

const {sort, ariaSort} = useTableSort<keyof SortBy>(sortBy, setActiveColumnsSortParam)

function setActiveColumnsSortParam() {
	sortByParam.value = (Object.keys(sortBy.value) as (keyof SortBy)[])
		.filter(prop => activeColumns.value[camelCase(prop) as keyof typeof activeColumns.value])
		.reduce<SortBy>((obj, key) => {
			obj[key] = sortBy.value[key]
			return obj
		}, {})
}

// TODO: re-enable opening task detail in modal
// const router = useRouter()
const taskDetailRoutes = computed(() => Object.fromEntries(
	tasks.value.map(({id}) => ([
		id,
		{
			name: 'task.detail',
			params: {id},
			// state: { backdropView: router.currentRoute.value.fullPath },
		},
	])),
))
</script>

<style lang="scss" scoped>
// A calm, scannable table: quiet uppercase headers, hairline rows, titles in text colour (link blue
// on every cell made the whole grid shout "click me" at once) and muted secondary columns.
.table {
	background: transparent;

	// .table.has-actions (content.scss) adds a top rule and clips overflow for other tables. Here
	// the card edge already draws the top, and clipping would stop the pinned title column from
	// sticking. Repeating .has-actions makes this outrank the global rule by specificity instead of
	// relying on which stylesheet the production bundle happens to load last.
	&.has-actions {
		border-block-start: 0;
		overflow: visible;
	}

	th,
	td {
		padding: .625rem .75rem;
		border-color: hsla(var(--grey-500-hsl), .14);
		border-width: 0 0 1px;
		vertical-align: middle;
	}

	// Everything but the title stays on one line. On a phone the table scrolls sideways rather than
	// squeezing dates and labels into towers of one word per line.
	td:not(.table-view__title) {
		white-space: nowrap;
	}

	thead th {
		color: var(--grey-500);
		font-size: .6875rem;
		font-weight: 700;
		letter-spacing: .06em;
		text-transform: uppercase;
		white-space: nowrap;
	}

	// The current sort column reads darker so it is clear what the order is.
	thead th[aria-sort] {
		color: var(--text-strong);

		:deep(.sort__icon) {
			color: var(--primary);
		}
	}

	// Sort toggles were bare 12px icons; give them a real hit area.
	thead th > .base-button {
		display: inline-flex;
		align-items: center;
		justify-content: center;
		inline-size: 1.75rem;
		block-size: 1.75rem;
		margin-inline-start: .125rem;
		border-radius: 6px;
		vertical-align: middle;

		@media (pointer: coarse) {
			inline-size: 2.25rem;
			block-size: 2.25rem;
		}

		&:hover {
			background: hsla(var(--grey-500-hsl), .12);
		}
	}

	// Hover lives on the cells, not the row, so the sticky title cell can stay opaque while it does.
	&.is-hoverable tbody tr:not(.is-selected):hover {
		background: transparent;
	}

	&.is-hoverable tbody tr:hover > td {
		background: color-mix(in srgb, var(--grey-500) 6%, var(--white));
	}

	.user {
		margin: 0;
	}
}

.table-view__index a {
	color: var(--grey-500);
	font-size: .8125rem;
	font-variant-numeric: tabular-nums;
}

.table-view__labels {
	// Without a floor the cell shrinks to one label wide and five labels stack into a tower.
	min-inline-size: 10rem;
}

.table-view__project a {
	color: var(--grey-600);
}

.table-view__title {
	min-inline-size: 14rem;
	max-inline-size: 32rem;
	// A pasted URL as a title must wrap, not stretch the column across the screen.
	overflow-wrap: anywhere;

	a {
		color: var(--text-strong);
		font-weight: 500;

		&:hover {
			color: var(--primary);
		}
	}
}

.is-done .table-view__title a {
	color: var(--grey-500);
}

td.date-table-cell {
	color: var(--grey-600);
	font-size: .875rem;
}

td.date-table-cell.is-overdue {
	color: var(--danger-text);
	font-weight: 600;
}

.table-view__percent {
	display: inline-flex;
	align-items: center;
	gap: .5rem;
	color: var(--grey-600);
	font-size: .8125rem;
	font-variant-numeric: tabular-nums;
}

.table-view__percent-bar {
	inline-size: 3rem;
	block-size: 4px;
	border-radius: 999px;
	background: hsla(var(--grey-500-hsl), .18);
	overflow: hidden;

	> span {
		display: block;
		block-size: 100%;
		border-radius: inherit;
		background: var(--primary);
	}
}

// On a phone the title column pins to the left edge while the rest scrolls under it, so you never
// lose track of which task a date or label belongs to. It needs the card colour to cover what
// slides beneath it.
@media screen and (max-width: $tablet) {
	.table th,
	.table td {
		padding-inline: .5rem;
	}

	.table-view__title {
		position: sticky;
		inset-inline-start: 0;
		z-index: 1;
		min-inline-size: 12rem;
		max-inline-size: 15rem;
		background: var(--white);
		// A hairline on the pinned edge, so the columns sliding under it read as going behind it.
		box-shadow: inset -1px 0 0 hsla(var(--grey-500-hsl), .14);
	}
}

.table-view__add-task {
	padding: .75rem .75rem .25rem;
}

// Sixteen columns in one long list was a scroll; two columns fits them on one screen.
.columns-filter {
	margin: 0;

	:deep(.card-content .content) {
		display: grid;
		grid-template-columns: repeat(2, minmax(8.5rem, 1fr));
		gap: .125rem 1rem;
	}

	// Finger-sized rows on touch screens; the 24px rows were easy to miss.
	@media (pointer: coarse) {
		:deep(.card-content .content > *) {
			display: flex;
			align-items: center;
			min-block-size: 2.5rem;
		}
	}
}

.link-share-view .card {
	border: none;
	box-shadow: none;
}
</style>
