<template>
	<div
		ref="card"
		class="task loader-container draggable"
		:class="{
			'is-loading': showLoading,
			'draggable': !loadingInternal,
			'is-done': task.done,
			'has-light-text': !colorIsDark(color),
			'has-custom-background-color': color ?? undefined,
		}"
		:style="{'background-color': color ?? undefined}"
		:data-task-id="task.id"
		:data-project-id="task.project_id"
		:data-is-overdue="isOverdue || undefined"
		@click.exact="openTaskDetail()"
		@click.ctrl="() => toggleTaskDone(task)"
		@click.meta="() => toggleTaskDone(task)"
	>
		<img
			v-if="coverImageBlobUrl"
			:src="coverImageBlobUrl"
			alt=""
			class="kanban-card__cover"
		>
		<div class="kanban-card__body">
			<span
				v-if="projectTitle"
				class="project-title"
			>
				{{ projectTitle }}
			</span>

			<!-- Hierarchy, top to bottom: what it is (title), how it's sorted (labels), when it's due,
				then quiet metadata. Ticking it off happens right on the card instead of a hidden ctrl+click. -->
			<div class="kanban-card__heading">
				<button
					type="button"
					class="kanban-card__check"
					:aria-pressed="task.done"
					:aria-label="task.done ? $t('task.detail.undone') : $t('task.detail.markAsDone', {task: task.title})"
					@click.stop="toggleTaskDone(task)"
				>
					<Icon icon="check" />
				</button>
				<h3 class="kanban-card__title">
					<RouterLink
						:to="{ name: 'task.detail', params: {id: task.id} }"
						class="kanban-card__title-link"
						draggable="false"
						@click.exact.prevent.stop="openTaskDetail()"
						@click.ctrl.stop
						@click.meta.stop
					>
						{{ task.title }}
					</RouterLink>
				</h3>
				<!-- The id is reference, not content: small and muted at the end of the title line, so it
					never needs a footer row of its own. -->
				<span class="task-id">
					{{ getTaskIdentifier(task) }}
					<span
						v-if="showTaskPosition"
						class="tw:text-red-600 tw:ps-2"
					>
						{{ task.position }}
					</span>
				</span>
			</div>

			<Labels
				class="kanban-card__labels"
				:labels="task.labels"
			/>

			<ProgressBar
				v-if="task.percent_done > 0"
				class="task-progress"
				:value="task.percent_done * 100"
			/>

			<div class="footer">
				<span
					v-if="hasDueDate"
					v-tooltip="formatDateLong(task.due_date)"
					class="due-date"
					:class="`due-date--${dueUrgency}`"
				>
					<OverdueIndicator v-if="isOverdue" />
					<Icon
						v-else
						:icon="['far', 'calendar-alt']"
					/>
					<time :datetime="formatISO(task.due_date)">
						{{ formatDisplayDate(task.due_date) }}
					</time>
				</span>
				<PriorityLabel
					:priority="task.priority"
					:done="task.done"
					class="is-inline-flex is-align-items-center"
				/>

				<!-- Everything after the spacer is secondary: icons say "there is more inside", and assignees
					close the row the way they do on most boards. -->
				<span class="footer__spacer" />
				<span
					v-if="task.attachments.length > 0"
					class="icon"
					role="img"
					:aria-label="$t('task.attributes.attachment', task.attachments.length)"
				>
					<Icon icon="paperclip" />
				</span>
				<span
					v-if="!isEditorContentEmpty(task.description)"
					class="icon"
				>
					<Icon icon="align-left" />
				</span>
				<span
					v-if="task.repeat_after > 0"
					class="icon"
				>
					<Icon icon="history" />
				</span>
				<CommentCount
					:task="task"
					class="project-task-icon"
				/>
				<ChecklistSummary
					:task="task"
					class="checklist"
				/>
				<AssigneeList
					v-if="task.assignees.length > 0"
					class="kanban-card__assignees"
					:assignees="task.assignees"
					:avatar-size="22"
				/>
			</div>
		</div>
	</div>
</template>

<script lang="ts" setup>
import {computed, onBeforeUnmount, onMounted, ref, useTemplateRef, watch} from 'vue'
import {useRouter} from 'vue-router'

import {useGlobalNow} from '@/composables/useGlobalNow'

import PriorityLabel from '@/components/tasks/partials/PriorityLabel.vue'
import OverdueIndicator from '@/components/tasks/partials/OverdueIndicator.vue'
import ProgressBar from '@/components/misc/ProgressBar.vue'
import Labels from '@/components/tasks/partials/Labels.vue'
import ChecklistSummary from './ChecklistSummary.vue'
import CommentCount from './CommentCount.vue'

import {getHexColor, getTaskIdentifier} from '@/helpers/task'
import type {Task as ITask} from '@/client/generated'
import type {TaskResponse} from '@/client/queries/tasks'
import {canPreviewImage} from '@/helpers/attachmentPreview'
import {fetchAttachmentUrl, releaseAttachmentUrl} from '@/helpers/attachments'
import {ApiError} from '@/client/problem'

import {formatDateLong, formatDisplayDate, formatISO} from '@/helpers/time/formatDate'
import {colorIsDark} from '@/helpers/color/colorIsDark'
import {useUpdateTaskMutation} from '@/client/queries/taskMutations'
import AssigneeList from '@/components/tasks/partials/AssigneeList.vue'
import {playPopSound} from '@/helpers/playPop'
import {isEditorContentEmpty} from '@/helpers/editorContentEmpty'
import {useProjects} from '@/composables/useProjects'
import {useDelayedLoading} from '@/composables/useDelayedLoading'
import {TASK_REPEAT_MODES} from '@/types/IRepeatMode'

const props = defineProps<{
	task: TaskResponse,
	projectId: number,
}>()

const emit = defineEmits<{
	'taskCompletedRecurring': [task: ITask]
}>()

const router = useRouter()
const updateTask = useUpdateTaskMutation()

const loadingInternal = ref(false)
const showLoading = useDelayedLoading(loadingInternal)

const color = computed(() => getHexColor(props.task.hex_color))

const projectList = useProjects()

const projectTitle = computed(() => {
	if (props.projectId === props.task.project_id) {
		return
	}
	
	const project = projectList.projects[props.task.project_id]
	return project?.title
})

const showTaskPosition = computed(() => window.DEBUG_TASK_POSITION)

const {now} = useGlobalNow()
const isOverdue = computed(() => (
	!props.task.done &&
	props.task.due_date !== null &&
	new Date(props.task.due_date ?? 0).getTime() > 0 &&
	new Date(props.task.due_date ?? 0).getTime() <= now.value.getTime()
))

const hasDueDate = computed(() => new Date(props.task.due_date ?? 0).getTime() > 0)

// The due chip carries the card's urgency: late is red, due within a day is amber, the rest stays
// neutral so the warm colours keep meaning something. A done task is never urgent.
const DUE_SOON_MS = 24 * 60 * 60 * 1000
const dueUrgency = computed<'overdue' | 'soon' | 'later'>(() => {
	if (isOverdue.value) {
		return 'overdue'
	}
	const untilDue = new Date(props.task.due_date ?? 0).getTime() - now.value.getTime()
	if (!props.task.done && untilDue <= DUE_SOON_MS) {
		return 'soon'
	}
	return 'later'
})

async function toggleTaskDone(task: TaskResponse) {
	const isRecurringTask = task.repeat_after > 0 || task.repeat_mode === TASK_REPEAT_MODES.REPEAT_MODE_MONTH
	const wasBeingMarkedDone = !task.done
	
	loadingInternal.value = true
	try {
		const updatedTask = await updateTask.mutateAsync({
			...task,
			done: !task.done,
		})

		if (updatedTask.done) {
			playPopSound()
		}
		
		// Emit event if this was a recurring task being marked as done
		if (isRecurringTask && wasBeingMarkedDone && updatedTask.done) {
			emit('taskCompletedRecurring', updatedTask)
		}
	} finally {
		loadingInternal.value = false
	}
}

function openTaskDetail() {
	router.push({
		name: 'task.detail',
		params: {id: props.task.id},
		state: {backdropView: router.currentRoute.value.fullPath},
	})
}

const coverImageBlobUrl = ref<string | null>(null)

function showCoverImage(url: string | null) {
	releaseAttachmentUrl(coverImageBlobUrl.value)
	coverImageBlobUrl.value = url
}

let coverRequest = 0
let coverRetry: ReturnType<typeof setTimeout> | undefined
// the server answers 503 while its preview queue is full
const COVER_RETRY_DELAY = 5000

async function maybeDownloadCoverImage(retryWhenBusy = true) {
	clearTimeout(coverRetry)
	const request = ++coverRequest
	if (!props.task.cover_image_attachment_id) {
		showCoverImage(null)
		return
	}

	const attachment = props.task.attachments.find(a => a.id === props.task.cover_image_attachment_id)
	if (!attachment || !canPreviewImage(attachment)) {
		return
	}

	try {
		const url = await fetchAttachmentUrl({id: attachment.id!, task_id: props.task.id}, 'lg')
		if (request !== coverRequest) {
			releaseAttachmentUrl(url)
			return
		}
		showCoverImage(url)
	} catch (error) {
		// the cover is decorative, the card works without it
		if (retryWhenBusy && request === coverRequest && error instanceof ApiError && error.status === 503) {
			coverRetry = setTimeout(() => maybeDownloadCoverImage(false), COVER_RETRY_DELAY)
		}
	}
}

const card = useTemplateRef<HTMLElement>('card')
const hasBeenVisible = ref(false)
let visibilityObserver: IntersectionObserver | undefined

// rootMargin only grows the viewport; buckets scroll on their own and need scrollMargin
const COVER_PRELOAD_MARGIN = '200px'

onMounted(() => {
	visibilityObserver = new IntersectionObserver(
		entries => {
			if (!entries.some(entry => entry.isIntersecting)) {
				return
			}
			hasBeenVisible.value = true
			visibilityObserver?.disconnect()
		},
		{
			rootMargin: COVER_PRELOAD_MARGIN,
			scrollMargin: COVER_PRELOAD_MARGIN,
		},
	)
	visibilityObserver.observe(card.value!)
})

watch(
	[hasBeenVisible, () => props.task.cover_image_attachment_id],
	([visible]) => {
		if (visible) {
			maybeDownloadCoverImage()
		}
	},
)

onBeforeUnmount(() => {
	visibilityObserver?.disconnect()
	clearTimeout(coverRetry)
	coverRequest++
	showCoverImage(null)
})
</script>

<style lang="scss" scoped>
$task-background: var(--white);
// Matches $card-radius in ProjectKanban.vue (drop slot, add-column button).
$card-radius: 14px;

.task {
	-webkit-touch-callout: none; // iOS Safari
	user-select: none;
	cursor: pointer;
	// Two layers: a tight edge so the card reads on a light page, and a soft wide one for lift.
	box-shadow: 0 1px 2px hsla(var(--grey-500-hsl), .12), 0 4px 16px -8px hsla(var(--grey-500-hsl), .28);
	display: block;

	font-size: .875rem;
	border-radius: $card-radius;
	background: $task-background;
	overflow: hidden;
	transition: box-shadow .15s ease;

	&:hover {
		box-shadow: 0 1px 2px hsla(var(--grey-500-hsl), .16), 0 8px 24px -10px hsla(var(--grey-500-hsl), .4);
	}

	&.loader-container.is-loading::after {
		inline-size: 1.5rem;
		block-size: 1.5rem;
		inset-block-start: calc(50% - .75rem);
		inset-inline-start: calc(50% - .75rem);
		border-width: 2px;
	}

	.kanban-card__cover {
		display: block;
		inline-size: 100%;
		// A fixed band keeps tall photos from turning one card into the whole column.
		block-size: 7.5rem;
		object-fit: cover;
	}

	.kanban-card__body {
		padding: .75rem .875rem .8125rem;
		display: flex;
		flex-direction: column;
		gap: .5rem;
	}

	.kanban-card__heading {
		display: flex;
		align-items: flex-start;
		gap: .5rem;
	}

	// Round tick in front of the title. Empty ring until hovered or done, so a column of open tasks
	// stays calm. Sits above the touch drag handle (z-index 1) so it can be tapped on phones.
	.kanban-card__check {
		position: relative;
		z-index: 2;
		flex: none;
		inline-size: 1.125rem;
		block-size: 1.125rem;
		margin-block-start: .125rem;
		padding: 0;
		display: inline-flex;
		align-items: center;
		justify-content: center;
		border: 1.5px solid var(--grey-400);
		border-radius: 50%;
		background: transparent;
		color: transparent;
		font-size: .625rem;
		cursor: pointer;
		transition: background-color .15s, border-color .15s, color .15s;

		// Invisible 40px hit area around the 18px ring, for fingers.
		&::before {
			content: '';
			position: absolute;
			inset: -.7rem;
		}

		&:hover,
		&:focus-visible {
			border-color: var(--success);
			color: var(--success);
		}
	}

	.kanban-card__title {
		margin: 0;
		// Take the whole line; as a shrink-to-fit flex item the line clamp wrapped titles early.
		flex: 1 1 auto;
		min-inline-size: 0;
		font-family: $family-sans-serif;
		font-size: .9375rem;
		// global.scss sets every heading to 400 !important, so a heavier title has to say !important too.
		font-weight: 600 !important;
		line-height: 1.4;
		color: var(--text-strong);
		word-break: break-word;
		// Three lines is enough to recognise a task; the rest is one tap away.
		display: -webkit-box;
		-webkit-line-clamp: 3;
		-webkit-box-orient: vertical;
		overflow: hidden;
	}

	.kanban-card__title-link {
		color: inherit;
		text-decoration: none;
	}

	// Labels keep their own colours; only the shape changes to a small pill.
	.kanban-card__labels :deep(.tag) {
		margin: 0;
		block-size: auto;
		padding: .0625rem .5rem;
		border-radius: 999px;
		font-size: .6875rem;
		font-weight: 600;
		line-height: 1.6;
	}

	.footer {
		background: transparent;
		padding: 0;
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		gap: .375rem .5rem;
		color: var(--grey-500);
		font-size: .75rem;

		:deep(.checklist-summary) {
			padding-inline-start: 0;
			font-size: .75rem;
		}

		:deep(.comment-count) {
			font-size: .75rem;
		}

		.icon {
			inline-size: auto;
			block-size: auto;
		}

		// Priority as coloured text, no chip: the due date is the one chip on the card.
		.priority-label {
			font-size: .75rem;
			font-weight: 600;
			padding: 0;
			background: transparent;

			.icon {
				block-size: 1rem;
				padding: 0 .2rem 0 0;
				margin-block-start: 0;
			}
		}
	}

	// A card with no dates, icons or people has nothing for the footer to say, so the row goes away
	// instead of leaving an empty band under the title.
	.footer:not(:has(> :not(.footer__spacer))) {
		display: none;
	}

	.footer__spacer {
		flex: 1 1 0;
		min-inline-size: 0;
	}

	.due-date {
		display: inline-flex;
		align-items: center;
		gap: .3rem;
		padding: .125rem .5rem;
		border-radius: 6px;
		font-weight: 600;
		font-variant-numeric: tabular-nums;
	}

	.due-date--later {
		background: hsla(var(--grey-500-hsl), .12);
		color: var(--grey-700);
	}

	.due-date--soon {
		background: hsla(var(--warning-h), var(--warning-s), var(--warning-l), .2);
		color: hsl(var(--warning-h), 100%, 26%);

		:root.dark & {
			color: hsl(var(--warning-h), 100%, 70%);
		}
	}

	.due-date--overdue {
		background: hsla(var(--danger-h), var(--danger-s), var(--danger-l), .12);
		color: var(--danger-text);
	}

	.task-id {
		flex: none;
		margin-inline-start: auto;
		padding-block-start: .1875rem;
		color: var(--grey-500);
		font-size: .6875rem;
		font-variant-numeric: tabular-nums;
	}

	.project-title {
		color: var(--grey-500);
		font-size: .75rem;
		font-weight: 600;
	}

	.kanban-card__assignees {
		display: flex;

		// AssigneeList prints usernames on phones; on a card the avatar is enough and the name
		// would push the row onto a second line.
		:deep(.user .username) {
			display: none;
		}

		:deep(.user) {
			display: inline;
			margin: 0;

			img {
				margin: 0;
			}
		}
	}

	// Finished cards step back: filled tick, muted struck-through title, faded metadata.
	&.is-done {
		.kanban-card__check {
			background: var(--success);
			border-color: var(--success);
			color: hsl(215, 27.9%, 16.9%);
		}

		.kanban-card__title {
			color: var(--grey-500);
			text-decoration: line-through;
			text-decoration-color: hsla(var(--grey-500-hsl), .6);
		}

		.kanban-card__labels,
		.task-progress,
		.footer,
		.kanban-card__cover {
			opacity: .6;
		}
	}

	&.is-moving {
		opacity: .5;
	}

	span {
		inline-size: auto;
	}

	&.has-custom-background-color {
		color: #000000; // pure black, not grey-800: guarantees 4.5:1 at the luminance flip point

		.kanban-card__title {
			color: inherit;
		}

		.kanban-card__check {
			border-color: currentColor;
		}

		.due-date {
			background: hsla(0, 0%, 100%, .55);
			color: inherit;
		}

		// beat component-level color: var(--grey-500) so secondary text tracks the guaranteed main text color
		.footer, .project-title, .task-id {
			color: inherit;
		}

		.footer :deep(.checklist-summary),
		.footer :deep(.comment-count) {
			color: inherit;
		}
	}

	&.has-light-text {
		--white: hsla(var(--white-h), var(--white-s), var(--white-l), var(--white-a)) !important;
		color: var(--white);

		.kanban-card__title {
			color: inherit;
		}

		.kanban-card__check {
			border-color: currentColor;
		}

		.due-date {
			background: hsl(215, 27.9%, 16.9%); // grey-800
			color: var(--white);
		}

		.footer {
			.icon svg {
				fill: var(--white);
			}
		}

		// beat component-level color: var(--grey-500) so secondary text tracks the guaranteed main text color
		.footer, .project-title, .task-id {
			color: inherit;
		}

		.footer :deep(.checklist-summary),
		.footer :deep(.comment-count) {
			color: inherit;
		}

		// var(--danger-text)/PriorityLabel's --danger-text fail on the dark grey-800 chip bg; brightened red keeps hue/sat, hits >= 4.5:1
		&[data-is-overdue] .due-date,
		.priority-label.high-priority {
			color: hsl(var(--danger-h), var(--danger-s), 68%);
		}
	}
}

// ProgressBar moves itself to the end (order: 1) on phones and grows like a row item elsewhere;
// on a card it stays a slim full-width bar right under the labels.
.task .task-progress {
	// Progress is about this card moving forward, so it takes the accent rather than grey.
	--progress-value-background-color: var(--primary);
	// The default track is a fixed light grey, which glares on dark cards.
	--progress-bar-background-color: hsla(var(--grey-500-hsl), .2);
	order: 0;
	flex: none;
	margin: 0;
	min-inline-size: 0;
	inline-size: 100%;
	block-size: 4px;
	border-radius: 4px;
}
</style>
