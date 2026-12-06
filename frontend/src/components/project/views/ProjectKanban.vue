<template>
	<ProjectWrapper
		class="project-kanban"
		:is-loading-project="isLoadingProject"
		:project-id="projectId"
		:view-id
	>
		<template #header>
			<div class="filter-container">
				<FilterPopup
					v-if="!isSavedFilterProject(project)"
					v-model="params"
					:view-id="viewId"
					:project-id="projectId"
					@update:modelValue="updateFilters"
				/>
			</div>
		</template>

		<template #default>
			<div class="kanban-view">
				<!-- Phones show one column at a time, so without this there is no way to see which columns
					exist or jump between them. Hidden on wider screens, where the columns are side by side. -->
				<nav
					v-if="buckets.length > 1"
					ref="columnNavRef"
					class="kanban-column-nav"
					:aria-label="$t('project.kanban.columnNav')"
				>
					<button
						v-for="(bucket, index) in buckets"
						:key="bucket.id"
						type="button"
						class="kanban-column-nav__item"
						:class="[`bucket--tone-${bucketTone(bucket, index)}`, {'is-active': index === activeBucketIndex}]"
						:aria-current="index === activeBucketIndex ? 'true' : undefined"
						@click="scrollToBucket(index)"
					>
						<span class="kanban-column-nav__dot" />
						<span class="kanban-column-nav__title">{{ bucket.title }}</span>
						<span class="kanban-column-nav__count">{{ bucket.count }}</span>
					</button>
				</nav>
				<div
					ref="kanbanRef"
					:class="{ 'is-loading': showInitialLoading, 'is-dragging': drag || dragBucket }"
					class="kanban kanban-bucket-container loader-container"
					@scroll.passive="updateActiveBucket"
				>
					<BucketDraggable
						v-bind="DRAG_OPTIONS"
						:model-value="buckets"
						group="buckets"
						:disabled="!canWrite || newTaskInputFocused"
						tag="ul"
						:item-key="({id}: BucketResponse) => `bucket${id}`"
						:component-data="bucketDraggableComponentData"
						@update:modelValue="updateBuckets"
						@end="updateBucketPosition"
						@start="() => dragBucket = true"
					>
						<template #item="{element: bucket, index: bucketIndex }">
							<li
								class="bucket"
								:class="[`bucket--tone-${bucketTone(bucket, bucketIndex)}`, {'is-collapsed': isCollapsed(bucket)}]"
								:data-bucket-id="bucket.id"
							>
								<div
									class="bucket-header"
									@click="() => unCollapseBucket(bucket)"
									@dragenter="() => expandWhileDragging(bucket)"
								>
									<span
										v-if="bucket.id !== 0 && view?.done_bucket_id === bucket.id"
										v-tooltip="$t('project.kanban.doneBucketHint')"
										class="icon is-small has-text-success mie-2"
										@click.stop="() => collapseBucket(bucket)"
									>
										<Icon icon="check-double" />
									</span>
									<h2
										class="title input"
										:contenteditable="(bucketTitleEditable && canWrite && !collapsedBuckets[bucket.id]) ? true : undefined"
										:spellcheck="false"
										@keydown.enter.prevent.stop="!$event.isComposing && ($event.target as HTMLElement).blur()"
										@keydown.esc.prevent.stop="!$event.isComposing && ($event.target as HTMLElement).blur()"
										@blur="saveBucketTitle(bucket.id, ($event.target as HTMLElement).textContent as string)"
										@click="focusBucketTitle"
									>
										{{ bucket.title }}
									</h2>
									<span
										v-if="bucket.limit > 0 || alwaysShowBucketTaskCount"
										v-tooltip="isBucketFull(bucket) ? $t('project.kanban.bucketLimitReached') : ''"
										:class="{'is-max': isBucketFull(bucket)}"
										class="limit"
									>
										<Icon
											v-if="isBucketFull(bucket)"
											icon="exclamation-circle"
											class="mie-1"
										/>
										{{ bucket.limit > 0 ? `${bucket.count}/${bucket.limit}` : bucket.count }}
										<span
											v-if="isBucketFull(bucket)"
											class="is-sr-only"
										>{{ $t('project.kanban.bucketLimitReachedShort') }}</span>
									</span>
									<!-- Quick add next to the title, so a long column needs no scrolling to its footer first.
										It opens the same footer input as the footer button. -->
									<button
										v-if="canCreateTasks && !collapsedBuckets[bucket.id] && !isBucketFull(bucket)"
										v-tooltip="$t('project.kanban.addTask')"
										type="button"
										class="bucket-header__add"
										:aria-label="$t('project.kanban.addTask')"
										@click.stop="toggleShowNewTaskInput(bucket.id)"
									>
										<Icon icon="plus" />
									</button>
									<Dropdown
										v-if="canWrite && !collapsedBuckets[bucket.id]"
										class="is-right options"
										trigger-icon="ellipsis-v"
										:trigger-label="$t('project.kanban.bucketOptions')"
										@close="() => showSetLimitInput = false"
									>
										<div
											v-if="showSetLimitInput"
											class="field has-addons"
										>
											<div class="control">
												<input
													ref="bucketLimitInputRef"
													v-focus.always
													:value="bucket.limit"
													class="input"
													type="number"
													min="0"
													@keyup.esc="() => showSetLimitInput = false"
													@keyup.enter="() => {setBucketLimit(bucket.id, true); showSetLimitInput = false}"
													@input="setBucketLimit(bucket.id)"
												>
											</div>
											<div class="control">
												<XButton
													v-cy="'setBucketLimit'"
													:aria-label="$t('misc.save')"
													:disabled="bucket.limit < 0"
													:icon="['far', 'save']"
													:shadow="false"
													@click="() => {setBucketLimit(bucket.id, true); showSetLimitInput = false}"
												/>
											</div>
										</div>
										<DropdownItem
											v-else
											@click.stop="showSetLimitInput = true"
										>
											{{
												$t('project.kanban.limit', {limit: bucket.limit > 0 ? bucket.limit : $t('misc.notSet')})
											}}
										</DropdownItem>
										<DropdownItem
											v-tooltip="$t('project.kanban.doneBucketHintExtended')"
											:icon-class="{'has-text-success': bucket.id === view?.done_bucket_id}"
											icon="check-double"
											@click.stop="toggleDoneBucket(bucket)"
										>
											{{ $t('project.kanban.doneBucket') }}
										</DropdownItem>
										<DropdownItem
											v-tooltip="$t('project.kanban.defaultBucketHint')"
											:icon-class="{'has-text-primary': bucket.id === view?.default_bucket_id}"
											icon="th"
											@click.stop="toggleDefaultBucket(bucket)"
										>
											{{ $t('project.kanban.defaultBucket') }}
										</DropdownItem>
										<DropdownItem
											icon="angles-up"
											@click.stop="() => collapseBucket(bucket)"
										>
											{{ $t('project.kanban.collapse') }}
										</DropdownItem>
										<DropdownItem
											v-tooltip="buckets.length <= 1 ? $t('project.kanban.deleteLast') : ''"
											class="has-text-danger"
											:class="{'is-disabled': buckets.length <= 1}"
											icon-class="has-text-danger"
											icon="trash-alt"
											@click.stop="() => deleteBucketModal(bucket.id)"
										>
											{{ $t('misc.delete') }}
										</DropdownItem>
									</Dropdown>
								</div>
								<div
									v-if="bucket.limit > 0 && !isCollapsed(bucket)"
									class="bucket-limit-bar"
									:class="{'is-max': isBucketFull(bucket)}"
								>
									<span :style="{inlineSize: `${Math.min(100, Math.round(bucket.count / bucket.limit * 100))}%`}" />
								</div>

								<TaskDraggable
									v-bind="DRAG_OPTIONS"
									:handle="taskDragHandle"
									:delay="isTouchDevice ? 300 : 1000"
									:model-value="bucket.tasks"
									:group="{name: 'tasks', put: shouldAcceptDrop(bucket) && !dragBucket}"
									:disabled="!canWrite"
									:data-bucket-index="bucketIndex"
									tag="ul"
									:item-key="(task: TaskResponse) => `bucket${bucket.id}-task${task.id}`"
									:component-data="getTaskDraggableTaskComponentData(bucket)"
									@update:modelValue="(tasks) => updateTasks(bucket.id, tasks)"
									@start="handleTaskDragStart"
									@end="updateTaskPosition"
								>
									<template #footer>
										<li
											v-if="canCreateTasks || bucket.tasks.length === 0"
											class="bucket-footer"
										>
											<p
												v-if="bucket.tasks.length === 0 && showNewTaskInput !== bucket.id"
												class="bucket-empty"
											>
												{{ $t('project.kanban.emptyBucket') }}
											</p>
											<div
												v-if="canCreateTasks && showNewTaskInput === bucket.id"
												class="field"
											>
												<div
													class="control"
													:class="{'is-loading': showTaskLoading}"
												>
													<input
														v-model="newTaskText"
														v-focus.always
														class="input"
														:disabled="initialLoading || taskLoading || undefined"
														:placeholder="$t('project.kanban.addTaskPlaceholder')"
														type="text"
														@focusout="toggleShowNewTaskInput(bucket.id)"
														@focusin="() => newTaskInputFocused = true"
														@keyup.enter="addTaskToBucket(bucket.id)"
														@keyup.esc="toggleShowNewTaskInput(bucket.id)"
													>
												</div>
												<p
													v-if="newTaskError[bucket.id] && newTaskText === ''"
													class="help is-danger"
												>
													{{ $t('project.create.addTitleRequired') }}
												</p>
											</div>
											<XButton
												v-else-if="canCreateTasks"
												v-tooltip="isBucketFull(bucket) ? $t('project.kanban.bucketLimitReached') : ''"
												class="is-fullwidth bucket-footer__add"
												:shadow="false"
												icon="plus"
												variant="secondary"
												:disabled="isBucketFull(bucket)"
												@click="toggleShowNewTaskInput(bucket.id)"
											>
												{{
													bucket.tasks.length === 0 ? $t('project.kanban.addTask') : $t('project.kanban.addAnotherTask')
												}}
											</XButton>
										</li>
									</template>

									<template #item="{element: task}">
										<li
											class="task-item"
											:data-task-id="task.id"
										>
											<span
												v-if="canWrite && isTouchDevice"
												class="handle"
												@click="openTask(task)"
												@touchstart.passive="onHandleTouchStart"
												@touchmove.passive="onHandleTouchMove"
											/>
											<KanbanCard
												class="kanban-card"
												:task="task"
												:project-id="projectId"
												@taskCompletedRecurring="handleRecurringTaskCompletion"
											/>
										</li>
									</template>
								</TaskDraggable>
							</li>
						</template>
					</BucketDraggable>

					<div
						v-if="canWrite && !initialLoading && buckets.length > 0"
						class="bucket new-bucket"
					>
						<input
							v-if="showNewBucketInput"
							v-model="newBucketTitle"
							v-focus.always
							:class="{'is-loading': showInitialLoading}"
							:disabled="showInitialLoading || undefined"
							class="input"
							:placeholder="$t('project.kanban.addBucketPlaceholder')"
							type="text"
							@blur="() => showNewBucketInput = false"
							@keyup.enter="createNewBucket"
							@keyup.esc="($event.target as HTMLInputElement).blur()"
						>
						<XButton
							v-else
							:shadow="false"
							class="is-transparent is-fullwidth has-text-centered"
							variant="secondary"
							icon="plus"
							@click="() => showNewBucketInput = true"
						>
							{{ $t('project.kanban.addBucket') }}
						</XButton>
					</div>
				</div>

				<Modal
					:enabled="showBucketDeleteModal"
					@close="showBucketDeleteModal = false"
					@submit="deleteBucket()"
				>
					<template #header>
						<span>{{ $t('project.kanban.deleteHeaderBucket') }}</span>
					</template>

					<template #text>
						<p>
							{{ $t('project.kanban.deleteBucketText1') }}<br>
							{{ $t('project.kanban.deleteBucketText2') }}
						</p>
					</template>
				</Modal>
			</div>
		</template>
	</ProjectWrapper>
</template>

<script setup lang="ts">
import {useKanban} from '@/composables/useKanban'
import {bucketHasMore, kanbanKeys, type BucketResponse} from '@/client/queries/kanban'
import {removeTaskFromBoard} from '@/client/queries/taskCache'
import {useUpdateTaskPositionMutation, useMoveTaskMutation} from '@/client/queries/taskMutations'
import {
	useCreateBucketMutation,
	useDeleteBucketMutation,
	useUpdateBucketMutation,
	useLoadBucketPageMutation,
} from '@/client/queries/kanbanMutations'
import {computed, nextTick, ref, watch, toRef, useTemplateRef} from 'vue'
import {useQuery, useQueryClient} from '@tanstack/vue-query'
import {useRouter} from 'vue-router'
import {useRouteQuery} from '@vueuse/router'
import {useI18n} from 'vue-i18n'
import {draggableFor} from '@/components/base/Draggable'
import type {SortableEvent} from 'sortablejs'

import {PERMISSIONS as Permissions} from '@/constants/permissions'

import {useQuickAddTask} from '@/composables/useQuickAddTask'
import {useDelayedLoading} from '@/composables/useDelayedLoading'
import {useTaskDragState} from '@/composables/useTaskDragState'
import {useAuthStore} from '@/stores/auth'

import ProjectWrapper from '@/components/project/ProjectWrapper.vue'
import FilterPopup from '@/components/project/partials/FilterPopup.vue'
import KanbanCard from '@/components/tasks/partials/KanbanCard.vue'
import Dropdown from '@/components/misc/Dropdown.vue'
import DropdownItem from '@/components/misc/DropdownItem.vue'

import {
	type CollapsedBuckets,
	getCollapsedBucketState,
	saveCollapsedBucketState,
} from '@/helpers/saveCollapsedBucketState'
import {calculateItemPosition} from '@/helpers/calculateItemPosition'

import {getSavedFilterIdFromProjectId, isSavedFilterProject} from '@/client/queries/projects'
import {savedFilterQuery} from '@/client/queries/savedFilters'
import {useCurrentProject} from '@/composables/useCurrentProject'
import {useTaskDragToProject} from '@/composables/useTaskDragToProject'
import type {TaskFilterParams, TaskResponse} from '@/client/queries/tasks'
import type {ProjectView} from '@/client/generated'
import {createProjectViewUpdate, useUpdateProjectViewMutation} from '@/client/queries/projectViews'

const props = defineProps<{
	isLoadingProject: boolean,
	projectId: number,
	viewId: number,
}>()
const BucketDraggable = draggableFor<BucketResponse>()
const TaskDraggable = draggableFor<TaskResponse>()

const projectId = toRef(props, 'projectId')

const DRAG_OPTIONS = {
	// sortable options
	animation: 150,
	ghostClass: 'ghost',
	dragClass: 'task-dragging',
	delayOnTouchOnly: true,
	delay: 1000,
	// With native drag sortable leaves the board to the browser's auto-scroll: Chrome's edge zone is ~20px, Firefox has none.
	forceAutoScrollFallback: true,
	scrollSensitivity: 100,
} as const

const MIN_SCROLL_HEIGHT_PERCENT = 0.25

const {t} = useI18n({useScope: 'global'})
const isCurrentProject = ({projectId: id}: {projectId: number}) => projectId.value === id
const updateDefaultBucket = useUpdateProjectViewMutation(t('project.kanban.defaultBucketSavedSuccess'), isCurrentProject)
const updateDoneBucket = useUpdateProjectViewMutation(t('project.kanban.doneBucketSavedSuccess'), isCurrentProject)

const {createNewTask, isLoading: quickAddLoading} = useQuickAddTask()
const {setDraggedTask} = useTaskDragState()
const authStore = useAuthStore()

const alwaysShowBucketTaskCount = computed(() => authStore.settings.frontend_settings.always_show_bucket_task_count)
const {handleTaskDropToProject} = useTaskDragToProject()
const positionMutation = useUpdateTaskPositionMutation()
const moveMutation = useMoveTaskMutation()

const savedFilter = useQuery(computed(() => savedFilterQuery(getSavedFilterIdFromProjectId(projectId.value)))).data

const taskContainerRefs = ref<{ [id: number]: HTMLElement }>({})
const bucketLimitInputRef = ref<HTMLInputElement | null>(null)

const drag = ref(false)
const dragBucket = ref(false)
const sourceBucket = ref(0)

const showBucketDeleteModal = ref(false)
const bucketToDelete = ref(0)
const bucketTitleEditable = ref(false)

const newTaskText = ref('')
const showNewTaskInput = ref<number | null>(null)

const newBucketTitle = ref('')
const showNewBucketInput = ref(false)
const newTaskError = ref<{ [id: number]: boolean }>({})
const newTaskInputFocused = ref(false)

const showSetLimitInput = ref(false)

const kanbanRef = useTemplateRef<HTMLElement>('kanbanRef')
const columnNavRef = useTemplateRef<HTMLElement>('columnNavRef')
// Which column the phone column navigator highlights: the one whose left edge is nearest the board's.
const activeBucketIndex = ref(0)

function bucketElements(): HTMLElement[] {
	return Array.from(kanbanRef.value!.querySelectorAll<HTMLElement>('li.bucket[data-bucket-id]'))
}

function updateActiveBucket() {
	const boardLeft = kanbanRef.value!.getBoundingClientRect().left
	let nearest = 0
	let nearestDistance = Infinity
	bucketElements().forEach((el, index) => {
		const distance = Math.abs(el.getBoundingClientRect().left - boardLeft)
		if (distance < nearestDistance) {
			nearest = index
			nearestDistance = distance
		}
	})
	activeBucketIndex.value = nearest
}

function scrollToBucket(index: number) {
	const target = bucketElements()[index]
	if (!target) {
		throw new Error(`No bucket element at index ${index}`)
	}
	target.scrollIntoView({behavior: 'smooth', inline: 'start', block: 'nearest'})
}

// Keep the highlighted chip visible when swiping past the edge of the navigator.
watch(activeBucketIndex, index => {
	const chip = columnNavRef.value?.children[index] as HTMLElement | undefined
	chip?.scrollIntoView({behavior: 'smooth', inline: 'nearest', block: 'nearest'})
})
const collapsedBuckets = ref<CollapsedBuckets>({})
const dragExpandedBuckets = ref(new Set<number>())

// URL-synchronized filter parameters
const filter = useRouteQuery('filter')
const s = useRouteQuery('s')

const params = ref<TaskFilterParams>({
	sort_by: [],
	order_by: [],
	filter: '',
	filter_include_nulls: false,
	q: '',
})

watch([filter, s], ([filterValue, sValue]) => {
	params.value.filter = String(filterValue ?? '')
	params.value.q = String(sValue ?? '')
}, { immediate: true })

function updateFilters(newParams: TaskFilterParams) {
	// Update all params
	params.value = { ...newParams }
	
	// Sync only filter and s to URL
	filter.value = newParams.filter || undefined
	s.value = newParams.q || undefined
}

const getTaskDraggableTaskComponentData = computed(() => (bucket: BucketResponse) => {
	return {
		ref: (el: HTMLElement) => setTaskContainerRef(bucket.id, el),
		onScroll: (event: Event) => handleTaskContainerScroll(bucket.id, event.target as HTMLElement),
		type: 'transition-group',
		name: !drag.value ? 'move-card' : null,
		class: [
			'tasks',
			{'dragging-disabled': !canWrite.value},
		],
	}
})

const bucketDraggableComponentData = computed(() => ({
	type: 'transition-group',
	name: !dragBucket.value ? 'move-bucket' : null,
	class: [
		'kanban-bucket-container',
		{'dragging-disabled': !canWrite.value},
	],
}))
const {currentProject: project} = useCurrentProject()
const view = computed(() => project.value?.views.find(view => view.id === props.viewId) as ProjectView || null)
const canWrite = computed(() =>
	typeof project.value?.max_permission === 'number' &&
	project.value.max_permission > Permissions.READ &&
	view.value?.bucket_configuration_mode === 'manual',
)
const canCreateTasks = computed(() => canWrite.value && projectId.value > 0)

const isTouchDevice = ref(false)
if (typeof window !== 'undefined') {
	isTouchDevice.value = !window.matchMedia('(hover: hover) and (pointer: fine)').matches
}
const taskDragHandle = computed(() => isTouchDevice.value ? '.handle' : undefined)

const router = useRouter()
const touchStartY = ref(0)

function openTask(task: TaskResponse) {
	router.push({
		name: 'task.detail',
		params: {id: task.id},
		state: {backdropView: router.currentRoute.value.fullPath},
	})
}

function onHandleTouchStart(e: TouchEvent) {
	touchStartY.value = e.touches[0].clientY
}

function onHandleTouchMove(e: TouchEvent) {
	if (drag.value) return

	const currentY = e.touches[0].clientY
	const deltaY = touchStartY.value - currentY
	const scrollContainer = (e.target as HTMLElement).closest('.tasks') as HTMLElement | null
	if (scrollContainer) {
		scrollContainer.scrollTop += deltaY
		touchStartY.value = currentY
	}
}

const boardParams = computed(() => ({...params.value, filter_timezone: authStore.settings.timezone}))
const board = useKanban(projectId, () => props.viewId, boardParams)
const queryClient = useQueryClient()
const buckets = board.buckets
const createBucketMutation = useCreateBucketMutation()
const deleteBucketMutation = useDeleteBucketMutation(t('project.kanban.deleteBucketSuccess'))
const updateBucketMutation = useUpdateBucketMutation()
const saveBucketTitleMutation = useUpdateBucketMutation(t('project.kanban.bucketTitleSavedSuccess'))
const saveBucketLimitMutation = useUpdateBucketMutation(t('project.kanban.bucketLimitSavedSuccess'))
const bucketPageMutation = useLoadBucketPageMutation()
const getBucketById = (id: number) => buckets.value.find(bucket => bucket.id === id)

type BucketPatch = {id: number} & Partial<Pick<BucketResponse, 'title' | 'limit' | 'position'>>

// The update is a PUT: the fields the caller does not touch come from the cached bucket.
function updateBucket(patch: BucketPatch, mutation = updateBucketMutation) {
	const cached = getBucketById(patch.id)
	if (!cached) return
	return mutation.mutateAsync({
		project: projectId.value,
		view: props.viewId,
		bucket: {title: cached.title, limit: cached.limit, position: cached.position, ...patch},
	})
}
const initialLoading = board.isLoading
const projectIdWithFallback = computed<number>(() => project.value?.id || projectId.value)

const taskLoading = computed(() => quickAddLoading.value || positionMutation.isPending.value)
const showInitialLoading = useDelayedLoading(initialLoading)
const showTaskLoading = useDelayedLoading(() => initialLoading.value || taskLoading.value)

watch(
	projectId,
	id => {
		if (!id) {
			return
		}
		collapsedBuckets.value = getCollapsedBucketState(id)
	},
	{immediate: true},
)

function setTaskContainerRef(id: number, el: HTMLElement) {
	if (!el) return
	taskContainerRefs.value[id] = el
}

function handleTaskContainerScroll(id: number, el: HTMLElement) {
	if (!el) {
		return
	}
	const scrollTopMax = el.scrollHeight - el.clientHeight
	const threshold = el.scrollTop + el.scrollTop * MIN_SCROLL_HEIGHT_PERCENT
	if (scrollTopMax > threshold) {
		return
	}

	// Mid-drag the copy in `buckets` is one task short, which would look like a missing page.
	const bucket = board.data.value?.buckets.find(item => item.id === id)
	if (bucketPageMutation.isPending.value || !bucket || !bucketHasMore(bucket)) return
	bucketPageMutation.mutate({
		project: projectId.value,
		view: props.viewId,
		params: boardParams.value,
		bucket: id!,
		page: (board.data.value?.pages[id!] ?? 1) + 1,
	})
}

function updateTasks(bucketId: number, tasks: BucketResponse['tasks']) {
	if (!board.dragBuckets.value) board.startDrag()
	board.dragBuckets.value = board.dragBuckets.value!.map(bucket => bucket.id === bucketId
		? {...bucket, tasks}
		: bucket)
}

async function updateTaskPosition(e: SortableEvent & {originalEvent?: MouseEvent}) {
	const project = projectId.value
	const view = props.viewId
	drag.value = false
	dragExpandedBuckets.value.clear()
	try {
		const {moved} = await handleTaskDropToProject(e, task => {
			// A moved task stays in a pseudo-project board (favorites, saved filters) until the board is re-read.
			if (project < 0) {
				removeTaskFromBoard(queryClient, kanbanKeys.board(project, view, boardParams.value), task.id)
			}
		})
		if (moved) return
		const bucket = buckets.value[Number(e.to.dataset.bucketIndex)]
		const index = bucket?.tasks.findIndex(task => task.id === Number(e.item.dataset.taskId)) ?? -1
		if (!bucket || index < 0) return
		const task = bucket.tasks[index]
		const before = bucket.tasks[index - 1]
		const after = bucket.tasks[index + 1]
		if (bucket.id !== sourceBucket.value) {
			const result = await moveMutation.mutateAsync({project, view, bucket: bucket.id, task})
			if (result.bucket_id !== undefined && result.bucket_id !== bucket.id) return
		}
		await positionMutation.mutateAsync({
			taskId: task.id,
			project_view_id: view,
			position: calculateItemPosition(before?.position ?? null, after?.position ?? null),
		})

		// Dropping at the top gives position 0, which the next task may already have.
		if (index === 0 && after?.position === 0) {
			const afterAfter = bucket.tasks[index + 2]
			await positionMutation.mutateAsync({
				taskId: after.id,
				project_view_id: view,
				position: calculateItemPosition(0, afterAfter?.position ?? null),
			})
		}
	} catch { return } finally {
		board.endDrag()
	}
}

function toggleShowNewTaskInput(bucketId: number) {
	if (initialLoading.value || taskLoading.value) {
		return
	}
	showNewTaskInput.value = showNewTaskInput.value === bucketId 
		? null
		: bucketId
	newTaskInputFocused.value = false
}

async function addTaskToBucket(bucketId: number) {
	if (newTaskText.value === '') {
		newTaskError.value[bucketId] = true
		return
	}
	newTaskError.value[bucketId] = false

	await createNewTask({
		title: newTaskText.value,
		bucket_id: bucketId,
		project_id: projectIdWithFallback.value,
	})
	newTaskText.value = ''
	scrollTaskContainerToTop(bucketId)

	const bucket = getBucketById(bucketId)
	if (bucket && isBucketFull(bucket)) {
		toggleShowNewTaskInput(bucketId)
	}
}

function scrollTaskContainerToTop(bucketId: number) {
	const bucketEl = taskContainerRefs.value[bucketId]
	if (!bucketEl) {
		return
	}
	bucketEl.scrollTop = 0
}

async function createNewBucket() {
	if (newBucketTitle.value === '') {
		return
	}

	await createBucketMutation.mutateAsync({
		project: projectId.value,
		view: props.viewId,
		bucket: {title: newBucketTitle.value},
	})
	newBucketTitle.value = ''
}

function deleteBucketModal(bucketId: number) {
	if (buckets.value.length <= 1) {
		return
	}

	bucketToDelete.value = bucketId
	showBucketDeleteModal.value = true
}

async function deleteBucket() {
	try {
		await deleteBucketMutation.mutateAsync({
			project: projectId.value,
			view: props.viewId,
			bucket: bucketToDelete.value,
		})
	} finally {
		showBucketDeleteModal.value = false
	}
}

/** This little helper allows us to drag a bucket around at the title without focusing on it right away. */
async function focusBucketTitle(e: Event) {
	bucketTitleEditable.value = true
	await nextTick()
	const target = e.target as HTMLInputElement
	target.focus()
}

async function saveBucketTitle(bucketId: number, bucketTitle: string) {
	
	const bucket = getBucketById(bucketId)
	if (bucket?.title === bucketTitle) {
		bucketTitleEditable.value = false
		return
	}
	
	await updateBucket({
		id: bucketId,
		title: bucketTitle,
	}, saveBucketTitleMutation)
	bucketTitleEditable.value = false
}

function updateBuckets(value: BucketResponse[]) {
	// (1) buckets get updated in store and tasks positions get invalidated
	board.dragBuckets.value = value
}

function handleRecurringTaskCompletion() {
	// Only reload if we're in a saved filter and the filter contains date fields
	if (!isSavedFilterProject(project.value)) {
		return
	}

	const savedFilterQueryString = savedFilter.value?.filters.filter ?? ''
	const filterContainsDateFields = savedFilterQueryString.includes('due_date') ||
		savedFilterQueryString.includes('start_date') ||
		savedFilterQueryString.includes('end_date')
		
	if (filterContainsDateFields) {
		// Reload the kanban board to refresh tasks that now match/don't match the filter
		board.refetch()
	}
}

// TODO: fix type
async function updateBucketPosition(e: { item: HTMLElement }) {
	// (2) bucket positon is changed
	dragBucket.value = false

	// Sortable reports a DOM index which can point past the last bucket, for example while a
	// deleted bucket is still leaving the transition group. The buckets are already updated here.
	const movedBucketId = parseInt(e.item.dataset.bucketId ?? '', 10)
	const bucketIndex = buckets.value.findIndex(b => b.id === movedBucketId)

	if (bucketIndex === -1) {
		board.endDrag()
		return
	}

	const bucketBefore = buckets.value[bucketIndex - 1] ?? null
	const bucketAfter = buckets.value[bucketIndex + 1] ?? null

	try {
		await updateBucket({
			id: movedBucketId,
			position: calculateItemPosition(
				bucketBefore !== null ? bucketBefore.position : null,
				bucketAfter !== null ? bucketAfter.position : null,
			),
		})
	} catch { /* Mutation reports the error. */ } finally { board.endDrag() }
}

async function saveBucketLimit(bucketId: number, limit: number) {
	if (limit < 0) {
		return
	}

	await updateBucket({
		id: bucketId,
		limit,
	}, saveBucketLimitMutation)
}

const setBucketLimitCancel = ref<ReturnType<typeof setTimeout> | null>(null)

async function setBucketLimit(bucketId: number, now: boolean = false) {
	const limit = parseInt(bucketLimitInputRef.value?.value || '')

	if (setBucketLimitCancel.value !== null) {
		clearTimeout(setBucketLimitCancel.value)
	}

	if (now) {
		return saveBucketLimit(bucketId, limit)
	}

	setBucketLimitCancel.value = setTimeout(saveBucketLimit, 2500, bucketId, limit)
}

// Buckets have no colour of their own in Vikunja, so the title tag cycles through a fixed set of tones
// by position. The done bucket is always green, so "finished" reads the same on every board.
const BUCKET_TONES = ['neutral', 'blue', 'amber', 'purple'] as const
type BucketTone = typeof BUCKET_TONES[number] | 'done'

function bucketTone(bucket: BucketResponse, index: number): BucketTone {
	if (bucket.id !== 0 && view.value?.done_bucket_id === bucket.id) {
		return 'done'
	}
	return BUCKET_TONES[index % BUCKET_TONES.length]
}

function isBucketFull(bucket: BucketResponse) {
	return bucket.limit > 0 && bucket.count >= bucket.limit
}

function shouldAcceptDrop(bucket: BucketResponse) {
	return (
		// When dragging from a bucket who has its limit reached, dragging should still be possible
		bucket.id === sourceBucket.value ||
		// If there is no limit set, dragging & dropping should always work
		bucket.limit === 0 ||
		// Disallow dropping to buckets which have their limit reached
		bucket.count < bucket.limit
	)
}

function dragstart(bucket: BucketResponse) {
	drag.value = true
	sourceBucket.value = bucket.id
}

function handleTaskDragStart(e: SortableEvent) {
	const taskId = Number(e.item.dataset.taskId)
	const bucketIndex = Number(e.from.dataset.bucketIndex)
	const bucket = buckets.value[bucketIndex]
	const task = bucket?.tasks.find(t => t.id === taskId)

	if (task) {
		board.startDrag()
		setDraggedTask(task)
	}
	dragstart(bucket)
}

function toggleDefaultBucket(bucket: BucketResponse) {
	const currentView = view.value
	if (!currentView?.id) {
		return
	}
	const defaultBucketId = currentView.default_bucket_id === bucket.id
		? 0
		: bucket.id

	updateDefaultBucket.mutate({
		projectId: projectId.value,
		viewId: currentView.id,
		view: createProjectViewUpdate({...currentView, default_bucket_id: defaultBucketId}),
	})
}

function toggleDoneBucket(bucket: BucketResponse) {
	const currentView = view.value
	if (!currentView?.id) {
		return
	}
	const doneBucketId = currentView.done_bucket_id === bucket.id
		? 0
		: bucket.id

	updateDoneBucket.mutate({
		projectId: projectId.value,
		viewId: currentView.id,
		view: createProjectViewUpdate({...currentView, done_bucket_id: doneBucketId}),
	})
}

function collapseBucket(bucket: BucketResponse) {
	collapsedBuckets.value[bucket.id] = true
	saveCollapsedBucketState(projectIdWithFallback.value, collapsedBuckets.value)
}

function isCollapsed(bucket: BucketResponse) {
	return collapsedBuckets.value[bucket.id] && !dragExpandedBuckets.value.has(bucket.id)
}

// Collapsed buckets hide their task list, leaving nothing to drop on.
function expandWhileDragging(bucket: BucketResponse) {
	if (drag.value && collapsedBuckets.value[bucket.id]) {
		dragExpandedBuckets.value.add(bucket.id)
	}
}

function unCollapseBucket(bucket: BucketResponse) {
	if (!collapsedBuckets.value[bucket.id]) {
		return
	}

	collapsedBuckets.value[bucket.id] = false
	saveCollapsedBucketState(projectIdWithFallback.value, collapsedBuckets.value)
}
</script>

<style lang="scss" scoped>
.control.is-loading {
  &::after {
    inset-block-start: 30%;
    inset-inline-end: 50%;
    transform: translate(-50%, 0);

	--loader-border-color: var(--grey-500);
  }
}
</style>


<style lang="scss">
$ease-out: all .3s cubic-bezier(0.23, 1, 0.32, 1);
$bucket-width: 300px;
$bucket-header-height: 48px;
// Shared by cards, the drop slot and the add-column button so the board reads as one shape.
$card-radius: 14px;
$bucket-right-margin: 1rem;
// On phones a column is the screen width minus the board padding and a ~1.75rem peek of the next
// column, so it is obvious there is more to swipe to.
$bucket-width-mobile: calc(100vw - 3.25rem);
$bucket-right-margin-mobile: .75rem;
$column-nav-height: 2.75rem;
$crazy-height-calculation: '100vh - 4.5rem - 1.5rem - 1rem - 1.5rem - 11px';
$crazy-height-calculation-tasks: '#{$crazy-height-calculation} - 1rem - 2.5rem - 2rem - #{$button-height} - 1rem';
$filter-container-height: '1rem - #{$switch-view-height}';

// Title tag colours, used by the column headers and the phone column navigator. Light values first,
// then dark mode, which Vikunja switches with a class on <html>.
.kanban-view {
	.bucket--tone-neutral {
		--bucket-tag-bg: hsl(220, 14%, 91%);
		--bucket-tag-fg: hsl(217, 19%, 27%);
		--bucket-tone: hsl(218, 11%, 65%);

		:root.dark & {
			--bucket-tag-bg: hsl(217, 19%, 24%);
			--bucket-tag-fg: hsl(216, 20%, 84%);
		}
	}

	.bucket--tone-blue {
		--bucket-tag-bg: hsl(228, 100%, 95%);
		--bucket-tag-fg: hsl(230, 52%, 43%);
		--bucket-tone: hsl(225, 85%, 60%);

		:root.dark & {
			--bucket-tag-bg: hsl(220, 45%, 20%);
			--bucket-tag-fg: hsl(222, 100%, 81%);
		}
	}

	.bucket--tone-amber {
		--bucket-tag-bg: hsl(41, 100%, 92%);
		--bucket-tag-fg: hsl(39, 100%, 26%);
		--bucket-tone: hsl(38, 92%, 50%);

		:root.dark & {
			--bucket-tag-bg: hsl(39, 55%, 16%);
			--bucket-tag-fg: hsl(39, 100%, 74%);
		}
	}

	.bucket--tone-purple {
		--bucket-tag-bg: hsl(266, 76%, 95%);
		--bucket-tag-fg: hsl(266, 59%, 45%);
		--bucket-tone: hsl(266, 70%, 60%);

		:root.dark & {
			--bucket-tag-bg: hsl(266, 35%, 20%);
			--bucket-tag-fg: hsl(266, 100%, 86%);
		}
	}

	.bucket--tone-done {
		--bucket-tag-bg: hsl(135, 44%, 94%);
		--bucket-tag-fg: hsl(142, 57%, 27%);
		--bucket-tone: hsl(142, 60%, 42%);

		:root.dark & {
			--bucket-tag-bg: hsl(150, 42%, 14%);
			--bucket-tag-fg: hsl(142, 60%, 70%);
		}
	}
}

// Sentence-case filter button that matches the segmented view switcher next to it.
.project-kanban .filter-container .button {
	min-block-size: 2.125rem;
	padding-inline: .75rem;
	border-radius: 10px;
	box-shadow: none;
	background: hsla(var(--grey-500-hsl), .12);
	color: var(--text-strong);

	&:hover {
		background: hsla(var(--grey-500-hsl), .2);
	}
}

.kanban-column-nav {
	display: none;

	@media screen and (max-width: $tablet) {
		display: flex;
		gap: .375rem;
		overflow-x: auto;
		scrollbar-width: none;
		margin: 0 -0.75rem .5rem;
		padding: 0 .75rem .25rem;
		block-size: $column-nav-height;
		align-items: center;

		&::-webkit-scrollbar {
			display: none;
		}
	}
}

.kanban-column-nav__item {
	flex: none;
	display: inline-flex;
	align-items: center;
	gap: .4rem;
	// 40px tall: comfortable to tap without stealing much of a phone screen.
	block-size: 2.5rem;
	padding: 0 .875rem;
	border: 0;
	border-radius: 999px;
	background: transparent;
	color: var(--grey-600);
	font: inherit;
	font-size: .875rem;
	font-weight: 500;
	cursor: pointer;
	white-space: nowrap;

	&.is-active {
		background: var(--bucket-tag-bg);
		color: var(--bucket-tag-fg);
		font-weight: 700;
	}
}

.kanban-column-nav__dot {
	inline-size: .5rem;
	block-size: .5rem;
	border-radius: 50%;
	background: var(--bucket-tone);
}

.kanban-column-nav__title {
	max-inline-size: 9rem;
	overflow: hidden;
	text-overflow: ellipsis;
}

.kanban-column-nav__count {
	font-size: .75rem;
	font-weight: 600;
	opacity: .75;
}

.kanban {
	overflow-x: auto;
	overflow-y: hidden;
	block-size: calc(#{$crazy-height-calculation});
	margin: 0 -1.5rem;
	padding: 0 1.5rem;

	&:focus, .bucket .tasks:focus {
		box-shadow: none;
	}

	@media screen and (max-width: $tablet) {
		block-size: calc(#{$crazy-height-calculation} - #{$filter-container-height} - #{$column-nav-height} + 9px);
		scroll-snap-type: x mandatory;
		// Bleeds to the screen edges by cancelling the app content's .75rem phone padding.
		margin: 0 -0.75rem;
		padding: 0 .75rem;
		scroll-padding-inline: .75rem;

		// Snapping undoes sortable's small auto-scroll steps, so the board never scrolls while dragging.
		&.is-dragging {
			scroll-snap-type: none;
		}
	}

	&-bucket-container {
		display: flex;
		list-style: none;
	}

	// Where a dragged card will land: a dashed slot in the accent colour instead of a grey box.
	.ghost {
		position: relative;

		* {
			opacity: 0;
		}

		&::after {
			content: '';
			position: absolute;
			display: block;
			inset: .375rem 4px;
			border: 2px dashed hsla(var(--primary-hsl), .55);
			background: hsla(var(--primary-hsl), .06);
			border-radius: $card-radius;
		}
	}

	.bucket {
		position: relative;

		margin: 0 $bucket-right-margin 0 0;
		max-block-size: calc(100% - 1rem); // 1rem spacing to the bottom
		min-block-size: 20px;
		inline-size: $bucket-width;
		display: flex;
		flex-direction: column;
		// Columns are open lanes on the page background rather than grey boxes: the cards carry the
		// structure. overflow stays hidden for the scroll container, so tasks keep inline padding below
		// to give the card shadows room.
		background: transparent;
		overflow: hidden;

		@media screen and (max-width: $tablet) {
			inline-size: $bucket-width-mobile;
			margin-inline-end: $bucket-right-margin-mobile;
			scroll-snap-align: start;
		}

		.tasks {
			overflow: hidden auto;
			block-size: 100%;
			list-style: none;
		}

		.task-item {
			background-color: transparent;
			padding: .3125rem 4px;
			position: relative;

			&:first-of-type {
				padding-block-start: .25rem;
			}

			&:last-of-type {
				padding-block-end: .5rem;
			}

			.handle {
				position: absolute;
				inset: 0;
				z-index: 1;
				opacity: 0;
				touch-action: none;
				-webkit-touch-callout: none;
				user-select: none;
			}
		}

		.no-move {
			transition: transform 0s;
		}

		h2 {
			margin: 0;
		}

		&.new-bucket {
			// Because of reasons, this button ignores the margin we gave it to the right.
			// To make it still look like it has some, we modify the container to have a padding of 1rem,
			// which is the same as the margin it should have. Then we make the container itself bigger
			// to hide the fact we just made the button smaller.
			min-inline-size: calc(#{$bucket-width} + 1rem);
			background: transparent;
			padding-block-start: .5rem;

			@media screen and (max-width: $tablet) {
				min-inline-size: $bucket-width-mobile;
				scroll-snap-align: start;
			}

			.button {
				background: transparent;
				border: 1.5px dashed var(--grey-300);
				border-radius: $card-radius;
				box-shadow: none;
				color: var(--grey-600);
				inline-size: 100%;

				&:hover {
					background: var(--white);
					border-color: var(--grey-400);
				}
			}
		}

		&.is-collapsed {
			align-self: flex-start;
			transform: rotate(90deg) translateY(-100%);
			transform-origin: top left;
			// Using negative margins instead of translateY here to make all other buckets fill the empty space
			margin-inline-end: calc((#{$bucket-width} - #{$bucket-header-height} - #{$bucket-right-margin}) * -1);
			cursor: pointer;
			// A folded column has no cards left to give it shape, so it gets a faint strip to click.
			background: var(--white);
			border-radius: $card-radius;
			box-shadow: var(--shadow-xs);

			// Phones swipe one column at a time, so a sideways strip would only be a dead stop.
			// There a folded column is just its header.
			@media screen and (max-width: $tablet) {
				transform: none;
				margin-inline-end: $bucket-right-margin-mobile;
				inline-size: auto;
				max-inline-size: $bucket-width-mobile;
			}

			.tasks, .bucket-footer, .bucket-limit-bar {
				display: none;
			}
		}
	}

	.bucket-header {
		background-color: transparent;
		display: flex;
		align-items: center;
		gap: .5rem;
		padding: .5rem 4px;
		block-size: $bucket-header-height;
		flex: none;

		.icon.has-text-success {
			cursor: pointer;
		}

		.limit {
			font-size: .8rem;
			font-weight: 500;
			color: var(--grey-500);
			white-space: nowrap;
			font-variant-numeric: tabular-nums;

			&.is-max {
				color: var(--danger-text);
				font-weight: 600;
			}
		}

		// The bucket title is a contenteditable Bulma input. Drawn as a soft coloured tag until it is
		// being edited, when it goes back to looking like a field.
		.title.input {
			block-size: auto;
			inline-size: auto;
			min-inline-size: 0;
			max-inline-size: 60%;
			overflow: hidden;
			text-overflow: ellipsis;
			white-space: nowrap;
			display: inline-block;
			cursor: pointer;
			padding: .25rem .75rem;
			border: 0;
			border-radius: 999px;
			box-shadow: none;
			background: var(--bucket-tag-bg);
			color: var(--bucket-tag-fg);
			font-size: .8125rem;
			font-weight: 700 !important;
			line-height: 1.4;

			&:focus {
				background: var(--white);
				color: var(--text);
				box-shadow: 0 0 0 2px hsla(var(--primary-hsl), .5);
				border-radius: 8px;
				text-overflow: clip;
				cursor: text;
			}
		}

		.bucket-header__add {
			margin-inline-start: auto;
			// 2.25rem: a real tap target on phones; the icon inside stays small.
			inline-size: 2.25rem;
			block-size: 2.25rem;
			display: inline-flex;
			align-items: center;
			justify-content: center;
			border: 0;
			border-radius: 10px;
			background: transparent;
			color: var(--grey-500);
			cursor: pointer;

			&:hover {
				background: var(--white);
				color: var(--text);
			}
		}

		// Keeps the menu at the far end whether or not the add button is shown.
		.options {
			margin-inline-start: auto;
		}

		.bucket-header__add + .options {
			margin-inline-start: 0;
		}
	}

	// How full a column is against its limit: fills in the column's tone, turns red at the limit.
	.bucket-limit-bar {
		flex: none;
		block-size: 3px;
		margin: -.125rem 4px .5rem;
		border-radius: 3px;
		background: hsla(var(--grey-500-hsl), .18);
		overflow: hidden;

		span {
			display: block;
			block-size: 100%;
			border-radius: 3px;
			background: var(--bucket-tone);
			transition: inline-size .3s ease;
		}

		&.is-max span {
			background: var(--danger);
		}
	}

	:deep(.dropdown-trigger) {
		padding: .5rem;
	}

	.bucket-footer {
		position: sticky;
		inset-block-end: 0;
		z-index: 2;
		block-size: min-content;
		padding: .3125rem 4px .5rem;
		// Matches the page so cards scrolling underneath the sticky footer disappear behind it.
		background-color: var(--site-background);
		transform: none;
		// At fractional device pixel ratios the scroll clip ends below the sticky footer, showing a sliver of tasks
		box-shadow: 0 1px 0 var(--site-background);

		.bucket-footer__add {
			justify-content: flex-start;
			min-block-size: 2.5rem;
			padding-inline: .75rem;
			background-color: transparent;
			box-shadow: none;
			color: var(--grey-600);
			font-weight: 500;
			border-radius: 10px;

			&:hover {
				background-color: var(--white);
				color: var(--text-strong);
			}
		}

		.input {
			min-block-size: 2.75rem;
			border-radius: 12px;
			box-shadow: 0 1px 2px hsla(var(--grey-500-hsl), .12);
		}
	}

	// An empty column still shows where cards go, and gives a generous target to drop onto.
	.bucket-empty {
		display: flex;
		align-items: center;
		justify-content: center;
		min-block-size: 5rem;
		margin: 0 0 .375rem;
		border: 1.5px dashed var(--grey-300);
		border-radius: $card-radius;
		color: var(--grey-500);
		font-size: .8125rem;
	}
}

// FIXME: This does not seem to work
.task-dragging {
	transform: rotateZ(3deg);
	transition: transform 0.18s ease;
}

.move-card-move {
	transform: rotateZ(3deg);
	transition: transform $transition-duration;
}

.move-card-leave-from,
.move-card-leave-to,
.move-card-leave-active {
	display: none;
}
</style>
