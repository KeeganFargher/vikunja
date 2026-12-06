<template>
	<div
		ref="card"
		class="task loader-container draggable"
		:class="{
			'is-loading': showLoading,
			'draggable': !loadingInternal,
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

			<h3 class="kanban-card__title">
				<Done
					class="kanban-card__done"
					:is-done="task.done"
					variant="small"
				/>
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

			<Labels
				class="kanban-card__labels"
				:labels="task.labels"
			/>

			<ProgressBar
				v-if="task.percent_done > 0"
				class="task-progress"
				:value="task.percent_done * 100"
			/>

			<!-- Due date leads the footer because it is what people scan a board for; the rest is quiet metadata,
				and the assignees sit at the far end the way they do on most boards. -->
			<div class="footer">
				<span
					v-if="new Date(task.due_date ?? 0).getTime() > 0"
					v-tooltip="formatDateLong(task.due_date)"
					class="due-date"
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
				<span class="task-id">
					{{ getTaskIdentifier(task) }}
					<span
						v-if="showTaskPosition"
						class="tw:text-red-600 tw:ps-2"
					>
						{{ task.position }}
					</span>
				</span>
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
					:avatar-size="24"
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
import Done from '@/components/misc/Done.vue'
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
	transition: box-shadow .15s ease, transform .15s ease;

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
		padding: .75rem .875rem .875rem;
		display: flex;
		flex-direction: column;
		gap: .5rem;
	}

	.kanban-card__title {
		margin: 0;
		font-family: $family-sans-serif;
		font-size: .925rem;
		font-weight: 600;
		line-height: 1.4;
		word-break: break-word;
		display: flex;
		align-items: baseline;
		gap: .375rem;
	}

	.kanban-card__title-link {
		color: inherit;
		text-decoration: none;
	}

	// Labels keep their own colours; only the shape changes to a small pill.
	.kanban-card__labels :deep(.tag) {
		margin: 0;
		block-size: auto;
		padding: .125rem .5rem;
		border-radius: 999px;
		font-size: .7rem;
		font-weight: 600;
		line-height: 1.5;
	}

	.footer {
		background: transparent;
		padding: 0;
		display: flex;
		flex-wrap: wrap;
		align-items: center;
		gap: .375rem .625rem;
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

		.priority-label {
			font-size: .75rem;
			padding: .125rem .5rem;
			border-radius: 6px;
			background: var(--grey-100);

			.icon {
				block-size: 1rem;
				padding: 0 .25rem 0 0;
				margin-block-start: 0;
			}
		}
	}

	// Due date as a small chip with its calendar icon; it turns warm when the task is late.
	.due-date {
		display: inline-flex;
		align-items: center;
		gap: .3rem;
		padding: .125rem .5rem;
		border-radius: 6px;
		background: var(--grey-100);
		color: var(--grey-700);
		font-weight: 500;
	}

	&[data-is-overdue] .due-date {
		background: hsla(var(--danger-h), var(--danger-s), var(--danger-l), .12);
		color: var(--danger-text);
	}

	.task-id {
		font-variant-numeric: tabular-nums;
	}

	.project-title {
		color: var(--grey-500);
		font-size: .75rem;
		font-weight: 500;
	}

	.kanban-card__assignees {
		margin-inline-start: auto;
		display: flex;

		:deep(.user) {
			display: inline;
			margin: 0;

			img {
				margin: 0;
			}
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

		.due-date,
		.footer .priority-label {
			background: hsla(0, 0%, 100%, .55);
			color: inherit;
		}

		// beat component-level color: var(--grey-500) so secondary text tracks the guaranteed main text color
		.footer, .project-title {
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

		.due-date,
		.footer .priority-label {
			background: hsl(215, 27.9%, 16.9%); // grey-800
			color: var(--white);
		}

		.footer {
			.icon svg {
				fill: var(--white);
			}
		}

		// beat component-level color: var(--grey-500) so secondary text tracks the guaranteed main text color
		.footer, .project-title {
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

// Sits inline before the title, so it is shrunk to a tag rather than a block.
.kanban-card__done {
	flex: none;
	font-size: .7rem;
}

.task-progress {
	margin: 0;
	inline-size: 100%;
	block-size: 4px;
	border-radius: 4px;
}
</style>
