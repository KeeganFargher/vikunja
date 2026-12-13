<template>
	<div
		ref="taskViewContainer"
		tabindex="-1"
		class="loader-container task-view-container"
		:class="{
			'is-loading': taskBusy || (!visible && !hasTrashNotice),
			'is-modal': isModal,
		}"
	>
		<div
			v-if="hasTrashNotice"
			class="task-view"
		>
			<BaseButton
				v-if="isModal"
				class="is-pulled-end"
				:aria-label="$t('misc.close')"
				@click="$emit('close')"
			>
				<Icon icon="times" />
			</BaseButton>
			<TaskInTrashNotice
				v-if="trashedTask"
				:in-trash="trashedTask"
			/>
			<ProjectInTrashNotice
				v-else-if="trashedProject"
				:in-trash="trashedProject"
			/>
		</div>
		<!-- Removing everything until the task is loaded to prevent empty initialization of other components -->
		<div
			v-else-if="visible"
			class="task-view"
		>
			<!-- Where the task lives and how to get back, then the title with the one action that
				matters most (done) beside it. Same place on phones and desktop, dialog and page. -->
			<header
				class="task-header"
				:class="{'has-close': isModal}"
			>
				<div class="task-header__nav">
					<BaseButton
						v-if="!isModal"
						v-tooltip="$t('task.detail.back')"
						class="back-button"
						:aria-label="$t('task.detail.back')"
						@click="goBack()"
					>
						<Icon icon="arrow-left" />
					</BaseButton>
					<nav
						v-if="project?.id"
						aria-label="Breadcrumb"
						class="subtitle"
					>
						<template
							v-for="p in projectList.getAncestors(project)"
							:key="p.id"
						>
							<a
								v-if="typeof router.options.history.state.back === 'string' && router.options.history.state.back.includes('/projects/'+p.id+'/')"
								v-shortcut="p.id === project?.id ? SHORTCUTS.taskDetail.openProject : ''"
								@click="router.back()"
							>
								{{ getProjectTitle(p) }}
							</a>
							<RouterLink
								v-else
								v-shortcut="p.id === project?.id ? SHORTCUTS.taskDetail.openProject : ''"
								:to="{ name: 'project.index', params: { projectId: p.id } }"
							>
								{{ getProjectTitle(p) }}
							</RouterLink>
							<span
								v-if="p.id !== project?.id"
								class="subtitle__separator"
								aria-hidden="true"
							>/</span>
						</template>
						<BucketSelect
							:task="task"
							:can-write="canWrite"
						/>
					</nav>
				</div>

				<div class="task-header__main">
					<Heading
						ref="heading"
						:task="task"
						:can-write="canWrite"
						:has-close="isModal"
						@close="$emit('close')"
					/>
					<XButton
						v-if="canWrite"
						v-shortcut="SHORTCUTS.taskDetail.done"
						:class="{'is-pending': !task.done}"
						class="button--mark-done d-print-none"
						:icon="task.done ? 'undo' : 'check'"
						variant="secondary"
						:shadow="false"
						@click="toggleTaskDone()"
					>
						{{ task.done ? $t('task.detail.undone') : $t('task.detail.done') }}
					</XButton>
				</div>

				<ChecklistSummary :task="task" />
			</header>

			<div
				class="task-body"
				:class="{'has-side': hasSidePanel}"
			>
				<!-- The task's properties, then chips to add the ones it doesn't have yet. These chips
					replace the old fifteen-button action list, which on phones sat below the description
					and every comment: setting a due date meant scrolling past the whole task. -->
				<section
					v-if="hasActiveProperties || canWrite"
					class="task-props"
					:aria-label="$t('task.detail.properties')"
				>
					<div class="task-props__grid details">
						<div
							v-if="activeFields.assignees"
							class="column assignees is-wide"
						>
							<!-- Assignees -->
							<div class="detail-title">
								<Icon icon="users" />
								{{ $t('task.attributes.assignees') }}
							</div>
							<EditAssignees
								v-if="canWrite"
								:ref="e => setFieldRef('assignees', e)"
								v-model="task.assignees"
								:project-id="task.project_id"
								:task-id="task.id"
							/>
							<AssigneeList
								v-else
								:assignees="task.assignees ?? []"
								class="mbs-2"
							/>
						</div>
						<!-- No "appear": a freshly opened task shouldn't flash every property blue,
							only the one you just added. -->
						<CustomTransition name="flash-background">
							<div
								v-if="activeFields.dueDate"
								class="column"
							>
								<!-- Due Date -->
								<div class="detail-title">
									<Icon icon="calendar" />
									{{ $t('task.attributes.dueDate') }}
								</div>
								<div class="date-input">
									<Datepicker
										ref="dueDatePicker"
										v-model="dueDateInput"
										:choose-date-label="$t('task.detail.chooseDueDate')"
										:title="$t('task.attributes.dueDate')"
										:disabled="taskBusy || !canWrite"
										@closeOnChange="saveTask()"
									/>
									<BaseButton
										v-if="task.due_date && canWrite"
										class="remove"
										:aria-label="$t('task.detail.removeDueDate')"
										@click="() => {task.due_date = '';saveTask()}"
									>
										<span class="icon is-small">
											<Icon icon="times" />
										</span>
									</BaseButton>
								</div>
							</div>
						</CustomTransition>
						<CustomTransition name="flash-background">
							<div
								v-if="activeFields.priority"
								class="column"
							>
								<!-- Priority -->
								<div class="detail-title">
									<Icon icon="exclamation-circle" />
									{{ $t('task.attributes.priority') }}
								</div>
								<PrioritySelect
									:ref="e => setFieldRef('priority', e)"
									v-model="task.priority"
									:disabled="!canWrite"
									@update:modelValue="setPriority"
								/>
							</div>
						</CustomTransition>
						<CustomTransition name="flash-background">
							<div
								v-if="activeFields.startDate"
								class="column"
							>
								<!-- Start Date -->
								<div class="detail-title">
									<Icon icon="play" />
									{{ $t('task.attributes.startDate') }}
								</div>
								<div class="date-input">
									<Datepicker
										ref="startDatePicker"
										v-model="startDateInput"
										:choose-date-label="$t('task.detail.chooseStartDate')"
										:title="$t('task.attributes.startDate')"
										:disabled="taskBusy || !canWrite"
										@closeOnChange="saveTask()"
									/>
									<BaseButton
										v-if="task.start_date && canWrite"
										class="remove"
										:aria-label="$t('task.detail.removeStartDate')"
										@click="() => {task.start_date = '';saveTask()}"
									>
										<span class="icon is-small">
											<Icon icon="times" />
										</span>
									</BaseButton>
								</div>
							</div>
						</CustomTransition>
						<CustomTransition name="flash-background">
							<div
								v-if="activeFields.endDate"
								class="column"
							>
								<!-- End Date -->
								<div class="detail-title">
									<Icon icon="stop" />
									{{ $t('task.attributes.endDate') }}
								</div>
								<div class="date-input">
									<Datepicker
										ref="endDatePicker"
										v-model="endDateInput"
										:choose-date-label="$t('task.detail.chooseEndDate')"
										:title="$t('task.attributes.endDate')"
										:disabled="taskBusy || !canWrite"
										@closeOnChange="saveTask()"
									/>
									<BaseButton
										v-if="task.end_date && canWrite"
										class="remove"
										:aria-label="$t('task.detail.removeEndDate')"
										@click="() => {task.end_date = '';saveTask()}"
									>
										<span class="icon is-small">
											<Icon icon="times" />
										</span>
									</BaseButton>
								</div>
							</div>
						</CustomTransition>
						<CustomTransition name="flash-background">
							<div
								v-if="activeFields.percentDone"
								class="column"
							>
								<!-- Progress -->
								<div class="detail-title">
									<Icon icon="percent" />
									{{ $t('task.attributes.percentDone') }}
								</div>
								<PercentDoneSelect
									:ref="e => setFieldRef('percentDone', e)"
									v-model="task.percent_done"
									:disabled="!canWrite"
									@update:modelValue="setPercentDone"
								/>
							</div>
						</CustomTransition>
						<CustomTransition name="flash-background">
							<div
								v-if="activeFields.color"
								class="column"
							>
								<!-- Color -->
								<div class="detail-title">
									<Icon icon="fill-drip" />
									{{ $t('task.attributes.color') }}
								</div>
								<ColorPicker
									:ref="e => setFieldRef('color', e)"
									v-model="taskColor"
									menu-position="bottom"
									@update:modelValue="saveTask()"
								/>
							</div>
						</CustomTransition>
						<CustomTransition name="flash-background">
							<div
								v-if="activeFields.reminders"
								class="column is-wide"
							>
								<!-- Reminders -->
								<div class="detail-title">
									<Icon :icon="['far', 'clock']" />
									{{ $t('task.attributes.reminders') }}
								</div>
								<Reminders
									:ref="e => setFieldRef('reminders', e)"
									v-model="task.reminders"
									:default-relative-to="remindersDefaultRelativeTo"
									:disabled="!canWrite"
									@update:modelValue="saveTask()"
								/>
							</div>
						</CustomTransition>
						<CustomTransition name="flash-background">
							<div
								v-if="activeFields.repeatAfter"
								class="column is-wide"
							>
								<!-- Repeat after -->
								<div class="is-flex is-justify-content-space-between">
									<div class="detail-title">
										<Icon icon="history" />
										{{ $t('task.attributes.repeat') }}
									</div>
									<BaseButton
										v-if="canWrite"
										class="remove"
										:aria-label="$t('task.detail.removeRepeat')"
										@click="removeRepeatAfter"
									>
										<span class="icon is-small">
											<Icon icon="times" />
										</span>
									</BaseButton>
								</div>
								<RepeatAfter
									:ref="e => setFieldRef('repeatAfter', e)"
									:model-value="task"
									:disabled="!canWrite"
									@update:modelValue="saveTask($event)"
								/>
							</div>
						</CustomTransition>
					</div>

					<!-- Labels -->
					<div
						v-if="activeFields.labels"
						class="labels-list details"
					>
						<div class="detail-title">
							<Icon icon="tags" />
							{{ $t('task.attributes.labels') }}
						</div>
						<EditLabels
							:ref="e => setFieldRef('labels', e)"
							v-model="task.labels"
							:disabled="!canWrite"
							:task-id="taskId"
							:creatable="!authStore.isLinkShareAuth"
							:creation-disabled-message="authStore.isLinkShareAuth ? $t('task.label.linkShareCannotCreate') : ''"
						/>
					</div>

					<!-- Chips stay mounted while hidden (v-show) because their keyboard shortcuts click
						them: pressing "d" must still open the due date picker when that chip is hidden
						because the task already has one, or when it sits behind "More". -->
					<div
						v-if="canWrite"
						v-show="visiblePropertyActions.length > 0 || showMoreChip"
						ref="propertyAdd"
						class="property-add d-print-none"
						role="group"
						:aria-label="$t('task.detail.addProperty')"
					>
						<BaseButton
							v-for="action in propertyActions"
							v-show="visiblePropertyActions.includes(action)"
							:key="action.field"
							v-shortcut="action.shortcut ?? ''"
							v-cy="action.cy ?? ''"
							:data-field="action.field"
							class="property-add__chip"
							@click="addProperty(action.field)"
						>
							<Icon
								:icon="action.icon"
								class="property-add__icon"
							/>
							{{ $t(action.label) }}
						</BaseButton>
						<BaseButton
							v-if="showMoreChip"
							class="property-add__chip is-more"
							:aria-expanded="false"
							@click="showMoreProperties()"
						>
							<Icon
								icon="ellipsis-h"
								class="property-add__icon"
							/>
							{{ $t('task.detail.moreProperties') }}
						</BaseButton>
					</div>
				</section>

				<div class="task-main detail-content">
					<!-- Description -->
					<div class="details content description">
						<Description
							:model-value="task"
							:can-write="canWrite"
						/>
					</div>

					<!-- Reactions -->
					<Reactions
						:model-value="task.reactions"
						entity-kind="tasks"
						:entity-id="task.id"
						class="details d-print-none"
						:disabled="!canWrite"
					/>

					<!-- Attachments -->
					<div
						v-show="activeFields.attachments || hasAttachments"
						class="content attachments"
					>
						<Attachments
							:ref="e => { setFieldRef('attachments', e); attachmentsRef = e as any }"
							:edit-enabled="canWrite"
							:task="task"
						/>
					</div>

					<!-- Time Tracking -->
					<div
						v-if="timeTrackingEnabled && activeFields.timeTracking"
						:ref="e => setFieldRef('timeTracking', e)"
						class="content time-tracking"
					>
						<TaskTimeTracking :task-id="task.id" />
					</div>

					<!-- Related Tasks -->
					<div
						v-if="activeFields.relatedTasks"
						class="content details mbe-0"
					>
						<h2 class="task-section-title">
							<span class="icon is-grey">
								<Icon icon="sitemap" />
							</span>
							{{ $t('task.attributes.relatedTasks') }}
						</h2>
						<RelatedTasks
							:ref="e => setFieldRef('relatedTasks', e)"
							:edit-enabled="canWrite"
							:initial-related-tasks="task.related_tasks"
							:project-id="task.project_id"
							:show-no-relations-notice="true"
							:task-id="taskId"
						/>
					</div>

					<!-- Move Task -->
					<div
						v-if="activeFields.moveProject"
						class="content details"
					>
						<h2 class="task-section-title">
							<span class="icon is-grey">
								<Icon icon="list" />
							</span>
							{{ $t('task.detail.move') }}
						</h2>
						<div class="field has-addons">
							<div class="control is-expanded">
								<ProjectSearch
									:ref="e => setFieldRef('moveProject', e)"
									:filter="project => project.id !== task.project_id"
									@update:modelValue="changeProject"
								/>
							</div>
						</div>
					</div>

					<!-- Comments -->
					<Comments
						:can-write="canWrite"
						:task-id="taskId"
						:project-id="task.project_id"
					/>

					<!-- Marker element for scroll-to-bottom button visibility -->
					<div
						ref="contentBottomMarker"
						class="content-bottom-marker"
					/>
				</div>

				<!-- What's left of the action panel: things you do to the task as a whole, not
					properties of it. Rare enough to sit after the comments on phones. -->
				<div
					v-if="canWrite || isModal"
					class="action-buttons d-print-none"
				>
					<template v-if="canWrite">
						<TaskSubscription
							entity="task"
							:entity-id="task.id"
							:model-value="task.subscription ?? null"
							@toggle="toggleSubscription"
						/>
						<XButton
							v-shortcut="SHORTCUTS.taskDetail.favorite"
							variant="secondary"
							:icon="task.is_favorite ? 'star' : ['far', 'star']"
							@click="toggleFavorite"
						>
							{{
								task.is_favorite ? $t('task.detail.actions.unfavorite') : $t('task.detail.actions.favorite')
							}}
						</XButton>
						<XButton
							v-shortcut="SHORTCUTS.taskDetail.moveProject"
							variant="secondary"
							icon="list"
							@click="setFieldActive('moveProject')"
						>
							{{ $t('task.detail.actions.moveProject') }}
						</XButton>
						<XButton
							variant="secondary"
							icon="copy"
							@click="duplicateCurrentTask"
						>
							{{ $t('task.detail.actions.duplicate') }}
						</XButton>
						<XButton
							v-shortcut="SHORTCUTS.taskDetail.delete"
							icon="trash-alt"
							:shadow="false"
							class="is-danger is-outlined has-no-border"
							@click="deleteTask()"
						>
							{{ $t('task.detail.actions.delete') }}
						</XButton>
					</template>

					<!-- Created / Updated [by] -->
					<CreatedUpdated :task="task" />
				</div>
			</div>
			<!-- Created / Updated [by] -->
			<CreatedUpdated
				v-if="!canWrite && !isModal"
				:task="task"
			/>
		</div>

		<BaseButton
			v-if="showScrollToCommentsButton"
			v-tooltip="$t('task.detail.scrollToBottom')"
			class="scroll-to-comments-button d-print-none"
			:aria-label="$t('task.detail.scrollToBottom')"
			@click="scrollToBottom"
		>
			<Icon icon="chevron-down" />
		</BaseButton>
	</div>
</template>

<script lang="ts" setup>
import {parseDateOrNull} from '@/helpers/parseDateOrNull'
import {ref, reactive, computed, watch, nextTick, onBeforeUnmount, onMounted, useTemplateRef, type ComponentPublicInstance} from 'vue'
import {useRouter, useRoute, type RouteLocation, onBeforeRouteLeave} from 'vue-router'
import {useI18n} from 'vue-i18n'
import {unrefElement, useDebounceFn, useElementSize, useIntersectionObserver, useMutationObserver} from '@vueuse/core'
import {klona} from 'klona/lite'

import {useTask} from '@/composables/useTask'
import {createTaskDraft, mergeTask} from '@/helpers/task'

import type {Task as ITask} from '@/client/generated'
import type {IconProp} from '@fortawesome/fontawesome-svg-core'
import type {ProjectResponse} from '@/client/queries/projects'

import {PRIORITIES} from '@/constants/priorities'
import {PERMISSIONS} from '@/constants/permissions'
import {PRO_FEATURE} from '@/constants/proFeatures'
import {SHORTCUTS} from '@/constants/shortcuts'

import BaseButton from '@/components/base/BaseButton.vue'

// partials
import Attachments from '@/components/tasks/partials/Attachments.vue'
import TaskTimeTracking from '@/components/time-tracking/TaskTimeTracking.vue'
import ChecklistSummary from '@/components/tasks/partials/ChecklistSummary.vue'
import ColorPicker from '@/components/input/ColorPicker.vue'
import Comments from '@/components/tasks/partials/Comments.vue'
import CreatedUpdated from '@/components/tasks/partials/CreatedUpdated.vue'
import Datepicker from '@/components/input/Datepicker.vue'
import Description from '@/components/tasks/partials/Description.vue'
import EditAssignees from '@/components/tasks/partials/EditAssignees.vue'
import EditLabels from '@/components/tasks/partials/EditLabels.vue'
import Heading from '@/components/tasks/partials/Heading.vue'
import ProjectSearch from '@/components/tasks/partials/ProjectSearch.vue'
import PercentDoneSelect from '@/components/tasks/partials/PercentDoneSelect.vue'
import PrioritySelect from '@/components/tasks/partials/PrioritySelect.vue'
import RelatedTasks from '@/components/tasks/partials/RelatedTasks.vue'
import Reminders from '@/components/tasks/partials/Reminders.vue'
import RepeatAfter from '@/components/tasks/partials/RepeatAfter.vue'
import TaskSubscription from '@/components/misc/Subscription.vue'
import CustomTransition from '@/components/misc/CustomTransition.vue'
import AssigneeList from '@/components/tasks/partials/AssigneeList.vue'
import BucketSelect from '@/components/tasks/partials/BucketSelect.vue'
import Reactions from '@/components/input/Reactions.vue'

import {getProjectTitle} from '@/helpers/getProjectTitle'
import {getDefaultProjectView, getProjectViewId} from '@/helpers/projectView'
import {scrollIntoView} from '@/helpers/scrollIntoView'
import {getScrollParent} from '@/helpers/getScrollParent'
import {TASK_REPEAT_MODES} from '@/types/IRepeatMode'
import {REMINDER_PERIOD_RELATIVE_TO_TYPES} from '@/types/IReminderPeriodRelativeTo'
import {playPopSound} from '@/helpers/playPop'
import {taskLoadErrorAction} from './taskDetailError'
import TaskInTrashNotice from '@/components/tasks/partials/TaskInTrashNotice.vue'
import ProjectInTrashNotice from '@/components/project/ProjectInTrashNotice.vue'

import {
	useUpdateTaskMutation,
	useDeleteTaskMutation,
	useFavoriteTaskMutation,
	useDuplicateTaskMutation,
	useMarkTaskReadMutation,
} from '@/client/queries/taskMutations'
import {useProjects} from '@/composables/useProjects'
import {useAuthStore} from '@/stores/auth'
import {useBaseStore} from '@/stores/base'
import {useConfigStore} from '@/stores/config'

import {useTitle} from '@/composables/useTitle'
import {useTaskDetailShortcuts} from '@/composables/useTaskDetailShortcuts'
import {useDelayedLoading} from '@/composables/useDelayedLoading'

import {error, success} from '@/message'
import type {Action as MessageAction} from '@/message'
import {useSetTaskSubscriptionMutation} from '@/client/queries/subscriptions'
import {useRestoreTaskMutation} from '@/client/queries/trash'
import {useFocusAfterRemoval} from '@/composables/useFocusAfterRemoval'

const props = defineProps<{
	taskId: number,
	backdropView?: RouteLocation['fullPath'],
}>()

defineEmits<{
	'close': [],
}>()

const router = useRouter()
const route = useRoute()
const {t} = useI18n({useScope: 'global'})

const projectList = useProjects()
const updateTask = useUpdateTaskMutation()
const deleteTaskMutation = useDeleteTaskMutation()
const restoreTaskMutation = useRestoreTaskMutation()
const favoriteTask = useFavoriteTaskMutation()
const duplicateTask = useDuplicateTaskMutation()
const markTaskRead = useMarkTaskReadMutation()
const subscriptionMutation = useSetTaskSubscriptionMutation()
const taskMutating = computed(() => [
	updateTask,
	deleteTaskMutation,
	favoriteTask,
	duplicateTask,
	markTaskRead,
].some(mutation => mutation.isPending.value))
const configStore = useConfigStore()
const authStore = useAuthStore()
const timeTrackingEnabled = computed(() => configStore.isProFeatureEnabled(PRO_FEATURE.TIME_TRACKING)
	&& !authStore.isLinkShareAuth)
const baseStore = useBaseStore()

const taskQuery = useTask(
	() => props.taskId ?? 0,
	() => [
		'reactions',
		'is_unread',
		'buckets',
		...(timeTrackingEnabled.value ? ['time_entries_count' as const] : []),
	],
)
const task = ref(createTaskDraft())

// Only fields edited here stay local; the rest follows the cache.
function followServerFields(loaded: ITask) {
	const {priority, percent_done, due_date, start_date, end_date, reminders, repeat_after, repeat_mode} = task.value
	task.value = {
		...createTaskDraft(klona(loaded)),
		priority,
		percent_done,
		due_date,
		start_date,
		end_date,
		reminders,
		repeat_after,
		repeat_mode,
	}
}

function seedTask(loaded: ITask) {
	task.value = createTaskDraft(klona(loaded))
	taskColor.value = task.value.hex_color ?? ''
}

const dueDateInput = computed({
	get: () => parseDateOrNull(task.value.due_date),
	set: (date: Date | string | null) => {
		task.value.due_date = parseDateOrNull(date)?.toISOString() ?? ''
	},
})
const startDateInput = computed({
	get: () => parseDateOrNull(task.value.start_date),
	set: (date: Date | string | null) => {
		task.value.start_date = parseDateOrNull(date)?.toISOString() ?? ''
	},
})
const endDateInput = computed({
	get: () => parseDateOrNull(task.value.end_date),
	set: (date: Date | string | null) => {
		task.value.end_date = parseDateOrNull(date)?.toISOString() ?? ''
	},
})
const hasAttachments = computed(() => (task.value.attachments?.length ?? 0) > 0)
const remindersDefaultRelativeTo = computed(() => {
	if (parseDateOrNull(task.value.due_date)) {
		return REMINDER_PERIOD_RELATIVE_TO_TYPES.DUEDATE
	}
	if (parseDateOrNull(task.value.start_date)) {
		return REMINDER_PERIOD_RELATIVE_TO_TYPES.STARTDATE
	}
	if (parseDateOrNull(task.value.end_date)) {
		return REMINDER_PERIOD_RELATIVE_TO_TYPES.ENDDATE
	}
	return null
})
const taskLoadError = computed(() => taskQuery.error.value ? taskLoadErrorAction(taskQuery.error.value) : null)
const trashedTask = computed(() => taskLoadError.value?.action === 'inTrash'
	? taskLoadError.value.inTrash
	: null)
const trashedProject = computed(() => taskLoadError.value?.action === 'projectInTrash'
	? taskLoadError.value.inTrash
	: null)
const hasTrashNotice = computed(() => trashedTask.value !== null || trashedProject.value !== null)
const taskNotFound = computed(() => hasTrashNotice.value || taskLoadError.value?.action === 'notFound')
const taskTitle = computed(() => {
	if (trashedProject.value) return t('trash.title')
	return trashedTask.value ? t('trash.taskInTrashTitle') : task.value.title
})
useTitle(taskTitle)

const lastProject = computed(() => {
	const backRoute = router.options.history.state?.back
	if (!backRoute || typeof backRoute !== 'string') {
		return null
	}

	const projectMatch = backRoute.match(/\/projects\/(-?\d+)/)
	if (!projectMatch || !projectMatch[1]) {
		return null
	}

	const id = parseInt(projectMatch[1])

	return projectList.projects[id] ?? null
})

const lastProjectOrTaskProject = computed(() => lastProject.value ?? project.value)

onBeforeRouteLeave(async () => {
	if (taskNotFound.value) {
		return
	}

	if (!lastProjectOrTaskProject.value) {
		await new Promise<void>((resolve) => {
			const timeout = setTimeout(() => {
				stop()
				resolve()
			}, 5000) // 5 second timeout

			const stop = watch(lastProjectOrTaskProject, (p) => {
				if (p) {
					clearTimeout(timeout)
					stop()
					resolve()
				}
			})
		})
	}

	if (lastProjectOrTaskProject.value) {
		baseStore.setCurrentProjectIfNotSet(lastProjectOrTaskProject.value)
	}
})

// We doubled the task color property here because verte does not have a real change property, leading
// to the color property change being triggered when the # is removed from it, leading to an update,
// which leads in turn to a change... This creates an infinite loop in which the task is updated, changed,
// updated, changed, updated and so on.
// To prevent this, we put the task color property in a separate value which is set to the task color
// when it is saved and loaded.
const taskColor = ref('')

// Used to avoid flashing of empty elements if the task content is not yet loaded.
const visible = ref(false)

const project = computed(() => projectList.projects[task.value.project_id ?? 0])

const projectRoute = computed(() => ({
	name: 'project.index',
	params: {projectId: task.value.project_id},
	hash: route.hash,
}))

const canWrite = computed(() => (
	(taskQuery.task.value?.max_permission ?? 0) > PERMISSIONS.READ
))

const isModal = computed(() => Boolean(props.backdropView))

const heading = ref<HTMLElement | null>(null)

async function scrollToHeading() {
	scrollIntoView(unrefElement(heading))
}

const attachmentsRef = ref<InstanceType<typeof Attachments> | null>(null)

const taskViewContainer = ref<HTMLElement | null>(null)
useFocusAfterRemoval(() => hasTrashNotice.value, () => taskViewContainer.value)
const scrollContainer = ref<HTMLElement | null>(null)
const contentBottomMarker = ref<HTMLElement | null>(null)
const bottomMarkerVisible = ref(true)
const isScrollable = ref(false)

function resolveScrollContainer() {
	// Null after unmount; deferred callers must not fall back to `document` then.
	if (!taskViewContainer.value) {
		return
	}

	scrollContainer.value = getScrollParent(taskViewContainer.value)
}

function updateScrollable() {
	const scroller = scrollContainer.value
	if (!scroller) {
		isScrollable.value = false
		return
	}

	isScrollable.value = scroller.scrollHeight > scroller.clientHeight + 1
}

const showScrollToCommentsButton = computed(() => {
	return isScrollable.value && !bottomMarkerVisible.value
})

function scrollToBottom() {
	if (!contentBottomMarker.value) {
		return
	}

	contentBottomMarker.value.scrollIntoView({
		behavior: 'smooth',
		block: 'end',
		inline: 'nearest',
	})
}

useIntersectionObserver(
	contentBottomMarker,
	([entry]) => {
		bottomMarkerVisible.value = entry?.isIntersecting ?? true
	},
	{threshold: 0.1},
)

const debouncedMutationHandler = useDebounceFn(async () => {
	await nextTick()
	resolveScrollContainer()
	updateScrollable()
}, 100)

useMutationObserver(
	taskViewContainer,
	debouncedMutationHandler,
	{subtree: true, childList: true},
)
onBeforeUnmount(() => debouncedMutationHandler.cancel())

const {height: scrollContainerHeight} = useElementSize(scrollContainer)
watch(scrollContainerHeight, () => updateScrollable())

onMounted(async () => {
	await nextTick()
	resolveScrollContainer()
	updateScrollable()
})

const taskBusy = useDelayedLoading(() => taskQuery.isFetching.value || taskMutating.value)


type FieldType =
	| 'assignees'
	| 'attachments'
	| 'color'
	| 'dueDate'
	| 'endDate'
	| 'labels'
	| 'moveProject'
	| 'percentDone'
	| 'priority'
	| 'relatedTasks'
	| 'reminders'
	| 'repeatAfter'
	| 'startDate'
	| 'timeTracking'

const activeFields: { [type in FieldType]: boolean } = reactive({
	assignees: false,
	attachments: false,
	color: false,
	dueDate: false,
	endDate: false,
	labels: false,
	moveProject: false,
	percentDone: false,
	priority: false,
	relatedTasks: false,
	reminders: false,
	repeatAfter: false,
	startDate: false,
	timeTracking: false,
})

function setActiveFields() {
	// Set all active fields based on values in the model
	activeFields.assignees = (task.value.assignees?.length ?? 0) > 0
	activeFields.attachments = (task.value.attachments?.length ?? 0) > 0
	activeFields.timeTracking = (task.value.time_entries_count ?? 0) > 0
	activeFields.dueDate = Boolean(parseDateOrNull(task.value.due_date))
	activeFields.endDate = Boolean(parseDateOrNull(task.value.end_date))
	activeFields.labels = (task.value.labels?.length ?? 0) > 0
	activeFields.percentDone = (task.value.percent_done ?? 0) > 0
	activeFields.priority = task.value.priority !== PRIORITIES.UNSET
	activeFields.relatedTasks = Object.keys(task.value.related_tasks ?? {}).length > 0
	activeFields.reminders = (task.value.reminders?.length ?? 0) > 0
	activeFields.repeatAfter = (task.value.repeat_after ?? 0) > 0
		|| task.value.repeat_mode !== TASK_REPEAT_MODES.REPEAT_MODE_DEFAULT
	activeFields.startDate = Boolean(parseDateOrNull(task.value.start_date))
}

watch(taskQuery.task, async (loaded, previous) => {
	if (!loaded) return
	if (loaded.id !== previous?.id) {
		seedTask(loaded)
		setActiveFields()
	} else {
		followServerFields(loaded)
	}
	if (loaded.is_unread) markTaskRead.mutateAsync(loaded.id).catch(() => {})
	if (lastProject.value) baseStore.setCurrentProjectIfNotSet(lastProject.value)
	await nextTick()
	if (loaded.id !== previous?.id) scrollToHeading()
	resolveScrollContainer()
	updateScrollable()
	visible.value = true
}, {immediate: true})
watch(taskLoadError, loadError => {
	switch (loadError?.action) {
		case 'notFound':
			router.replace({name: 'not-found'})
			break
		case 'report':
			error(taskQuery.error.value)
			visible.value = true
			break
	}
})

const activeFieldElements: { [id in FieldType]: HTMLElement | null } = reactive({
	assignees: null,
	attachments: null,
	color: null,
	dueDate: null,
	endDate: null,
	labels: null,
	moveProject: null,
	percentDone: null,
	priority: null,
	relatedTasks: null,
	reminders: null,
	repeatAfter: null,
	startDate: null,
	timeTracking: null,
})

const dueDatePicker = useTemplateRef<InstanceType<typeof Datepicker>>('dueDatePicker')
const startDatePicker = useTemplateRef<InstanceType<typeof Datepicker>>('startDatePicker')
const endDatePicker = useTemplateRef<InstanceType<typeof Datepicker>>('endDatePicker')

function setFieldRef(name: FieldType, e: Element | ComponentPublicInstance | null) {
	const element = e instanceof Element ? e : e?.$el
	activeFieldElements[name] = element instanceof HTMLElement ? element : null
}

function setFieldActive(fieldName: keyof typeof activeFields) {
	activeFields[fieldName] = true
	nextTick(() => {
		let datepicker: InstanceType<typeof Datepicker> | null = null
		switch (fieldName) {
			case 'dueDate':
				datepicker = dueDatePicker.value
				break
			case 'startDate':
				datepicker = startDatePicker.value
				break
			case 'endDate':
				datepicker = endDatePicker.value
				break
		}
		const el: HTMLElement | null = datepicker?.$el ?? activeFieldElements[fieldName]

		if (!el) {
			return
		}

		el.focus()

		// Finish scrolling before the datepicker sheet locks the page.
		scrollIntoView(el, datepicker ? 'instant' : 'smooth')

		datepicker?.open()
	})
}

// One chip per property the task can gain. The first five are what people set most; the rest
// wait behind "More" so a fresh task on a phone shows one short row instead of thirteen chips.
interface PropertyAction {
	field: FieldType
	label: string
	icon: IconProp
	shortcut?: string
	cy?: string
	secondary?: boolean
}

const propertyActions = computed<PropertyAction[]>(() => [
	{field: 'dueDate', label: 'task.attributes.dueDate', icon: 'calendar', shortcut: SHORTCUTS.taskDetail.dueDate},
	{field: 'assignees', label: 'task.attributes.assignees', icon: 'users', shortcut: SHORTCUTS.taskDetail.assignees, cy: 'taskDetail.assign'},
	{field: 'labels', label: 'task.attributes.labels', icon: 'tags', shortcut: SHORTCUTS.taskDetail.labels},
	{field: 'priority', label: 'task.attributes.priority', icon: 'exclamation-circle', shortcut: SHORTCUTS.taskDetail.priority},
	{field: 'reminders', label: 'task.attributes.reminders', icon: ['far', 'clock'], shortcut: SHORTCUTS.taskDetail.reminder},
	{field: 'startDate', label: 'task.attributes.startDate', icon: 'play', secondary: true},
	{field: 'endDate', label: 'task.attributes.endDate', icon: 'stop', secondary: true},
	{field: 'repeatAfter', label: 'task.attributes.repeat', icon: 'history', secondary: true},
	{field: 'percentDone', label: 'task.attributes.percentDone', icon: 'percent', secondary: true},
	{field: 'color', label: 'task.attributes.color', icon: 'fill-drip', shortcut: SHORTCUTS.taskDetail.color, secondary: true},
	{field: 'attachments', label: 'task.attachment.title', icon: 'paperclip', shortcut: SHORTCUTS.taskDetail.attachments, secondary: true},
	{field: 'relatedTasks', label: 'task.attributes.relatedTasks', icon: 'sitemap', shortcut: SHORTCUTS.taskDetail.relatedTasks, secondary: true},
	...(timeTrackingEnabled.value
		? [{field: 'timeTracking', label: 'task.detail.actions.timeTracking', icon: ['far', 'clock'], secondary: true} satisfies PropertyAction]
		: []),
])

const showAllProperties = ref(false)
const propertyAdd = useTemplateRef<HTMLElement>('propertyAdd')

// "More" disappears once pressed, so hand keyboard focus to the first chip it revealed instead of
// dropping it on the page.
async function showMoreProperties() {
	const firstRevealed = hiddenSecondaryActions.value[0]
	showAllProperties.value = true
	if (!firstRevealed) {
		return
	}
	await nextTick()
	propertyAdd.value?.querySelector<HTMLElement>(`[data-field="${firstRevealed.field}"]`)?.focus()
}

// Attachments count as shown once the task has any, since the section then has its own upload button.
function isPropertyShown(field: FieldType): boolean {
	return field === 'attachments'
		? activeFields.attachments || hasAttachments.value
		: activeFields[field]
}

const visiblePropertyActions = computed(() => propertyActions.value.filter(action =>
	!isPropertyShown(action.field) && (!action.secondary || showAllProperties.value)))

const hiddenSecondaryActions = computed(() => propertyActions.value.filter(action =>
	action.secondary && !isPropertyShown(action.field)))

// Shown even when every common property is already set, or the rest would be unreachable.
const showMoreChip = computed(() => !showAllProperties.value && hiddenSecondaryActions.value.length > 0)

// Only the fields that render as cells in the properties panel; attachments, relations and time
// tracking live in the main column.
const hasActiveProperties = computed(() => (
	['assignees', 'dueDate', 'priority', 'startDate', 'endDate', 'percentDone', 'color', 'reminders', 'repeatAfter', 'labels'] as const
).some(field => activeFields[field]))

// A read-only task with nothing set has nothing for a second column; it reads better full width.
const hasSidePanel = computed(() => canWrite.value || isModal.value || hasActiveProperties.value)

function addProperty(field: FieldType) {
	switch (field) {
		case 'attachments':
			openAttachments()
			return
		case 'relatedTasks':
			setRelatedTasksActive()
			return
		default:
			setFieldActive(field)
	}
}

function openAttachments() {
	activeFields.attachments = true
	nextTick(() => {
		const el = activeFieldElements.attachments
		if (el) {
			scrollIntoView(el)
		}
		attachmentsRef.value?.openFilePicker()
	})
}

async function saveTask(
	currentTask: ITask | null = null,
	undoCallback?: () => void,
) {
	if (currentTask === null) {
		currentTask = klona(task.value)
	}

	if (!canWrite.value) {
		return
	}

	currentTask.hex_color = taskColor.value

	// If no end date is being set, but a start date and due date,
	// use the due date as the end date
	if (
		!parseDateOrNull(currentTask.end_date) &&
		Boolean(parseDateOrNull(currentTask.start_date)) &&
		Boolean(parseDateOrNull(currentTask.due_date))
	) {
		currentTask.end_date = currentTask.due_date
	}

	seedTask(mergeTask(task.value, await updateTask.mutateAsync({...currentTask, id: currentTask.id!})))
	setActiveFields()

	let actions: MessageAction[] = []
	if (undoCallback) {
		actions = [{
			title: t('task.undo'),
			callback: undoCallback,
		}]
	}
	success({message: t('task.detail.updateSuccess')}, actions)
}

useTaskDetailShortcuts({
	task: () => task.value,
	taskTitle: () => taskTitle.value,
	onSave: saveTask,
	onDoneAndBack: markDoneAndGoBack,
})

async function deleteTask() {
	const id = task.value.id!
	const projectId = task.value.project_id
	let viewId: number | undefined
	try {
		const destinationProject = await projectList.loadProject(projectId)
		const view = destinationProject.views.find(view => view.id === getProjectViewId(projectId))
			?? getDefaultProjectView(destinationProject.views, authStore.settings.frontend_settings.default_view)
		viewId = view?.id
		await deleteTaskMutation.mutateAsync(id)
	} catch {
		return
	}
	await router.push(viewId
		? {
			name: 'project.view',
			params: {
				projectId,
				viewId,
			},
		}
		: {
			name: 'project.index',
			params: {projectId},
		})
	success({message: t('task.detail.deleteSuccess')}, [{
		title: t('task.undo'),
		callback: () => restoreTaskMutation.mutate(id),
	}], {takeFocus: true})
}

async function toggleTaskDone() {
	const newTask = {
		...task.value,
		done: !task.value.done,
	}

	if (newTask.done) {
		playPopSound()
	}

	await saveTask(
		newTask,
		toggleTaskDone,
	)
}

async function markDoneAndGoBack() {
	if (!canWrite.value || task.value.done) {
		return
	}

	// Keydown handlers bypass Vue's errorHandler, so surface save errors here.
	try {
		await toggleTaskDone()
	} catch (e) {
		error(e)
		return
	}
	goBack()
}

function goBack() {
	if (lastProject.value) {
		router.back()
		return
	}
	router.push(projectRoute.value)
}

async function changeProject(project: ProjectResponse | null) {
	if (project === null) {
		return
	}
	await saveTask({
		...task.value,
		project_id: project.id,
	})
	baseStore.setCurrentProject(project)
}

function toggleSubscription(subscribed: boolean) {
	if (subscriptionMutation.isPending.value) return
	subscriptionMutation.mutate({taskId: task.value.id!, subscribed})
}

async function toggleFavorite() {
	await favoriteTask.mutateAsync({...task.value, id: task.value.id!})
}

async function duplicateCurrentTask() {
	const duplicatedTask = await duplicateTask.mutateAsync(task.value.id!)
	if (duplicatedTask) {
		success({message: t('task.detail.duplicateSuccess')})
		router.push({
			name: 'task.detail',
			params: {id: duplicatedTask.id},
		})
	}
}

async function setPriority(priority: number) {
	const newTask: ITask = {
		...task.value,
		priority,
	}

	return saveTask(newTask)
}

async function setPercentDone(percentDone: number) {
	const newTask: ITask = {
		...task.value,
		percent_done: percentDone,
	}

	return saveTask(newTask)
}

async function removeRepeatAfter() {
	task.value.repeat_after = 0
	task.value.repeat_mode = TASK_REPEAT_MODES.REPEAT_MODE_DEFAULT
	await saveTask()
}

function setRelatedTasksActive() {
	setFieldActive('relatedTasks')

	// If the related tasks are already available, show the form again
	const el = activeFieldElements['relatedTasks']
	if (!el) {
		return
	}
	for (const child of Array.from(el.children)) {
		if ((child as HTMLElement).id === 'showRelatedTasksFormButton') {
			(child as HTMLElement).click()
			break
		}
	}
}
</script>

<style lang="scss" scoped>
.task-view-container {
	// simulate sass lighten($primary, 30) by increasing lightness 30% to 73%
	--primary-light: hsla(var(--primary-h), var(--primary-s), 73%, var(--primary-a));
	padding-block-end: 0;

	@media screen and (min-width: $desktop) {
		padding-block-end: 1rem;
	}
}

.task-view {
	padding-block-start: 1rem;
	padding-inline: .5rem;
	background-color: var(--site-background);

	@media screen and (min-width: $desktop) {
		padding: 1rem;
	}
}

.is-modal .task-view {
	border-radius: 16px;
	padding: 1.5rem 2rem 2rem;
	color: var(--text);
	background-color: var(--site-background) !important;

	@media screen and (width <= calc(#{$desktop} + 1px)) {
		border-radius: 0;
		padding: 1rem;
	}
}

.task-view * {
	transition: opacity 50ms ease;
}

.is-loading .task-view * {
	opacity: 0;
}

// ---- Header: path back, title, done ----

.task-header {
	margin-block-end: 1.25rem;

	// The dialog's close button sits in the top corner until the dialog is wide enough for it to
	// move outside; keep the breadcrumb and the done button clear of it.
	&.has-close {
		@media screen and (max-width: $desktop) {
			padding-inline-end: 3.25rem;
		}
	}
}

.task-header__nav {
	display: flex;
	align-items: center;
	gap: .5rem;
	min-block-size: 2.25rem;
	margin-block-end: .5rem;
}

// A round icon button instead of the "← Back to project" text link: same job, a third of the room.
.back-button {
	flex: none;
	display: flex;
	align-items: center;
	justify-content: center;
	inline-size: 2.25rem;
	block-size: 2.25rem;
	border-radius: 50%;
	color: var(--grey-600);
	background: hsla(var(--grey-500-hsl), .1);
	transition: background-color $transition, color $transition;

	&:hover,
	&:focus-visible {
		background: hsla(var(--grey-500-hsl), .18);
		color: var(--text-strong);
	}

	@media (pointer: coarse) {
		inline-size: 2.75rem;
		block-size: 2.75rem;
	}
}

// Breadcrumb: where the task lives, quietly.
.subtitle {
	display: flex;
	flex-wrap: wrap;
	align-items: center;
	min-inline-size: 0;
	margin: 0;
	color: var(--grey-500);
	font-size: .875rem;
	line-height: 1.4;

	a {
		color: var(--grey-700);
		font-weight: 500;

		&:hover {
			color: var(--text-strong);
		}
	}
}

.subtitle__separator {
	color: var(--grey-400);
	margin-inline: .375rem;
}

.task-header__main {
	display: flex;
	align-items: center;
	gap: 1rem;

	> .heading {
		flex: 1 1 auto;
		min-inline-size: 0;
	}

	@media screen and (max-width: $tablet) {
		flex-direction: column;
		align-items: stretch;
		gap: .625rem;
	}
}

// The task's main action. A soft green pill beside the title rather than a full-width neon block:
// clearly the thing to press, without shouting louder than the title it finishes. The extra
// .task-view keeps these rules ahead of the button's own variant styles whatever order the
// stylesheets load in.
.task-view .button.button--mark-done {
	flex: none;
	gap: .5rem;
	min-block-size: 2.5rem;
	padding-inline: 1rem 1.125rem;
	border: 1px solid transparent;
	border-radius: 999px;
	box-shadow: none;
	font-weight: 600;
	background: hsla(var(--grey-500-hsl), .12);
	color: var(--text);

	&:hover {
		background: hsla(var(--grey-500-hsl), .2);
	}

	:deep(.icon) {
		color: inherit;
	}

	&.is-pending {
		background: hsla(var(--success-h), var(--success-s), var(--success-l), .16);
		border-color: hsla(var(--success-h), var(--success-s), var(--success-l), .4);
		color: hsl(var(--success-h), 70%, 26%);

		&:hover {
			background: hsla(var(--success-h), var(--success-s), var(--success-l), .26);
		}

		:root.dark & {
			color: hsl(var(--success-h), 60%, 62%);
		}
	}

	@media (pointer: coarse) {
		min-block-size: 2.75rem;
	}

	@media screen and (max-width: $tablet) {
		align-self: flex-start;
	}
}

.checklist-summary {
	padding-inline-start: .25rem;
}

// ---- Body: properties, main column, actions ----

// Phones and tablets: one column in reading order (properties, description and comments, then the
// actions). Desktop: description and comments on the left, properties and actions in a side column.
.task-body {
	display: grid;
	grid-template-columns: minmax(0, 1fr);
	gap: 0 2rem;

	&.has-side {
		@media screen and (min-width: $desktop) {
			grid-template-columns: minmax(0, 1fr) 17.5rem;
			grid-template-rows: auto 1fr;
			grid-template-areas: "main props" "main actions";

			> .task-props {
				grid-area: props;
			}

			> .task-main {
				grid-area: main;
			}

			> .action-buttons {
				grid-area: actions;
			}
		}
	}
}

.task-props {
	min-inline-size: 0;
	margin-block-end: 1.25rem;
}

.task-main {
	min-inline-size: 0;

	// The first section starts level with the side column instead of a heading's top margin below it.
	> .description :deep(h2.task-section-title) {
		margin-block-start: 0;
	}
}

.icon.is-grey {
	color: var(--grey-400);
}

.date-input {
	display: flex;
	align-items: center;
}

.remove {
	color: var(--danger);
	vertical-align: middle;
	padding-inline-start: .5rem;
	line-height: 1;
}

:deep(.datepicker) {
	inline-size: 100%;

	.show {
		color: var(--text);
		padding: .25rem .5rem;
		transition: background-color $transition;
		border-radius: $radius;
		display: block;
		margin: .1rem 0;
		inline-size: 100%;
		text-align: start;

		&:hover {
			background: var(--white);
		}
	}

	&.disabled .show:hover {
		background: transparent;
	}
}

.details {
	padding-block-end: 0.75rem;
	flex-flow: row wrap;
	margin-block-end: 0;

	// Small label above each value, so the values (not the labels) are what you read.
	.detail-title {
		display: flex;
		align-items: center;
		gap: .375rem;
		margin-block-end: .25rem;
		color: var(--grey-500);
		font-size: .75rem;
		font-weight: 600;

		.icon, svg {
			font-size: .75rem;
		}
	}

	.none {
		font-style: italic;
	}
}

// Each property is one small cell: two to a row on phones and tablets, one per row in the desktop
// side column. Assignees, reminders and repeat need the full width for their controls.
.task-props > .task-props__grid {
	display: grid;
	grid-template-columns: repeat(2, minmax(0, 1fr));
	gap: .5rem;
	margin: 0 0 .5rem;
	padding: 0;

	// With nothing set Vue leaves only comment nodes, which :empty ignores.
	&:empty {
		display: none;
	}

	.has-side & {
		@media screen and (min-width: $desktop) {
			grid-template-columns: minmax(0, 1fr);
		}
	}

	> .column {
		margin: 0;
		padding: .5rem .625rem .375rem;
		border-radius: 12px;
		background: var(--white);
		box-shadow: var(--surface-shadow-flat);
		min-inline-size: 0;
	}

	> .column.is-wide {
		grid-column: 1 / -1;
	}

	// The repeat controls are a small form; stretched across a tablet-wide cell its label and value
	// end up a screen apart.
	> .column :deep(.repeat-after-input) {
		max-inline-size: 24rem;
	}

	// The cell is already the box: its select or input shouldn't draw a second one until touched.
	> .column :deep(.select select),
	> .column :deep(.input:not(.has-defaults)) {
		background: transparent;
		border-color: transparent;
		box-shadow: none;
		padding-inline-start: .25rem;

		&:not(:disabled):hover,
		&:focus {
			background: var(--scheme-main);
			border-color: var(--border);
		}
	}
}

.task-props > .labels-list {
	padding: .5rem .625rem;
	margin-block-end: .5rem;
	border-radius: 12px;
	background: var(--white);
	box-shadow: var(--surface-shadow-flat);
}

.details.labels-list,
.assignees {
	:deep(.multiselect) {
		.input-wrapper {
			&:not(:focus-within, :hover) {
				background: transparent;
				border-color: transparent;
			}
		}
	}
}

:deep(.details),
:deep(.heading) {
	.input:not(.has-defaults),
	.textarea,
	.select:not(.has-defaults) select {
		cursor: pointer;
		transition: all $transition-duration;

		&::placeholder {
			color: var(--text-light);
			opacity: 1;
			font-style: italic;
		}

		&:not(:disabled) {
			&:hover,
			&:active,
			&:focus {
				background: var(--scheme-main);
				border-color: var(--border);
				cursor: text;
			}

			&:hover,
			&:active {
				cursor: text;
				border-color: var(--link)
			}
		}
	}

	.select:not(.has-defaults):after {
		opacity: 0;
	}

	.select:not(.has-defaults):hover:after {
		opacity: 1;
	}
}

// Dashed pills read as "add": each one turns into a property cell above when tapped.
.property-add {
	display: flex;
	flex-wrap: wrap;
	gap: .375rem;
}

.property-add__chip {
	display: inline-flex;
	align-items: center;
	gap: .375rem;
	min-block-size: 2rem;
	padding: .25rem .75rem;
	border: 1px dashed hsla(var(--grey-500-hsl), .45);
	border-radius: 999px;
	color: var(--grey-700);
	font-size: .8125rem;
	font-weight: 500;
	line-height: 1.2;
	transition: background-color $transition, border-color $transition, color $transition;

	&:hover,
	&:focus-visible {
		border-style: solid;
		border-color: color-mix(in srgb, var(--primary) 50%, transparent);
		background: color-mix(in srgb, var(--primary) 8%, transparent);
		color: var(--primary);
	}

	// "More" reveals chips rather than adding something, so it isn't dashed.
	&.is-more {
		border-style: solid;
		border-color: transparent;
		background: hsla(var(--grey-500-hsl), .1);
	}

	@media (pointer: coarse) {
		min-block-size: 2.5rem;
		padding-inline: .875rem;
	}
}

.property-add__icon {
	font-size: .75rem;
	color: var(--grey-500);

	.property-add__chip:hover &,
	.property-add__chip:focus-visible & {
		color: inherit;
	}
}

.attachments {
	margin-block-end: 0;

	table tr:last-child td {
		border-inline-end: none;
	}
}

// Things you do to the task as a whole: a quiet list under the properties on desktop, a two-column
// grid after the comments on phones. The extra .task-view keeps these ahead of the button's own
// variant styles whatever order the stylesheets load in.
.action-buttons {
	display: grid;
	grid-template-columns: repeat(2, minmax(0, 1fr));
	align-content: start;
	column-gap: .375rem;
	margin-block-start: .5rem;
	padding-block-start: .75rem;
	border-block-start: 1px solid var(--grey-200);

	// Created / updated spans both columns.
	> :not(.button) {
		grid-column: 1 / -1;
	}

	.has-side > & {
		@media screen and (min-width: $desktop) {
			grid-template-columns: minmax(0, 1fr);
			margin-block-start: 0;
		}
	}
}

.task-view .action-buttons .button {
	inline-size: 100%;
	margin-block-end: 2px;
	justify-content: flex-start;
	gap: .5rem;
	min-block-size: 2.25rem;
	padding-inline: .625rem;
	background: transparent;
	box-shadow: none;
	border-radius: 8px;
	color: var(--text);
	font-weight: 500;
	text-align: start;

	@media (pointer: coarse) {
		min-block-size: 2.75rem;
	}

	:deep(.icon) {
		color: var(--grey-500);
	}

	&:hover {
		background: hsla(var(--grey-500-hsl), .1);
		color: var(--text-strong);
	}

	&.is-danger {
		color: var(--danger-text);

		:deep(.icon) {
			color: inherit;
		}

		&:hover {
			background: hsla(var(--danger-h), var(--danger-s), var(--danger-l), .1);
		}
	}
}

.detail-content {
	@media print {
		inline-size: 100% !important;
	}
}

.scroll-to-comments-button {
	position: fixed;
	// Position above the keyboard shortcuts button (which is at bottom: calc(1rem - 4px))
	inset-block-end: calc(var(--bottom-banners-end-height, 0px) + 2.5rem);
	inset-inline-end: .75rem;
	z-index: 10;
	inline-size: 2rem;
	block-size: 2rem;
	border-radius: 100%;
	display: flex;
	align-items: center;
	justify-content: center;
	padding: 0;
	background-color: var(--site-background);
	border: 1px solid var(--grey-300);
	color: var(--grey-500);
	box-shadow: 0 2px 8px rgba(0, 0, 0, 0.15);
	transition: all $transition;

	&:hover {
		background-color: var(--grey-100);
		color: var(--grey-700);
	}

	@media screen and (max-width: $tablet) {
		// Hide on mobile since keyboard shortcuts button is also hidden
		display: none;
	}
}
</style>

<style lang="scss">
// global style to override position when the modal task detail is active
.modal-content .scroll-to-comments-button {
	inset-block-end: .75rem;
	inset-inline-end: 1rem;
}

// the task card spans the full width here, so the modal's white close button sits on it instead of the scrim
@media screen and (min-width: $tablet) and (max-width: $desktop) {
	.modal-dialog:has(.task-view-container.is-modal) .modal-container > .close {
		color: var(--text);
	}
}
</style>
