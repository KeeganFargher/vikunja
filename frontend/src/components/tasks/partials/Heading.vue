<template>
	<div class="heading">
		<div class="tw:flex tw:items-center tw:gap-2 task-properties">
			<div class="tw:flex tw:items-center tw:gap-2">
				<ColorBubble
					v-if="task.hex_color !== ''"
					:color="getHexColor(task.hex_color)"
				/>
				<BaseButton @click="copyUrl">
					<span class="title task-id">
						{{ textIdentifier }}
					</span>
				</BaseButton>
			</div>
			<Done
				:is-done="task.done"
			/>
			<BaseButton
				v-if="hasClose"
				:aria-label="$t('task.detail.closeTaskDetail')"
				class="close d-print-none"
				@click="$emit('close')"
			>
				<Icon icon="times" />
			</BaseButton>
		</div>
		<h1
			class="title input"
			:class="{'disabled': !canWrite}"
			:contenteditable="canWrite ? true : undefined"
			:tabindex="canWrite ? 0 : undefined"
			:aria-label="canWrite ? $t('task.attributes.title') : undefined"
			:spellcheck="false"
			@input="handleTitleInput"
			@blur="save($event.target as HTMLElement)"
			@keydown.enter.prevent.stop="!$event.isComposing && ($event.target as HTMLInputElement).blur()"
			@keydown.esc.prevent.stop="!$event.isComposing && cancel($event.target as HTMLInputElement)"
		>
			{{ (task.title ?? '').trim() }}
		</h1>
		<CustomTransition name="fade">
			<span
				v-if="loading && saving"
				class="is-inline-flex is-align-items-center"
			>
				<span class="loader is-inline-block mie-2" />
				{{ $t('misc.saving') }}
			</span>
			<span
				v-else-if="!loading && showSavedMessage"
				class="has-text-success is-inline-flex is-align-content-center"
			>
				<Icon
					icon="check"
					class="mie-2"
				/>
				{{ $t('misc.saved') }}
			</span>
		</CustomTransition>
	</div>
</template>

<script setup lang="ts">
import {ref, computed, onMounted, onBeforeUnmount, watch} from 'vue'
import {useRouter} from 'vue-router'
import {useI18n} from 'vue-i18n'

import {error} from '@/message'
import BaseButton from '@/components/base/BaseButton.vue'
import CustomTransition from '@/components/misc/CustomTransition.vue'
import ColorBubble from '@/components/misc/ColorBubble.vue'
import Done from '@/components/misc/Done.vue'

import {useCopyToClipboard} from '@/composables/useCopyToClipboard'
import {useDelayedLoading} from '@/composables/useDelayedLoading'
import {useUpdateTaskMutation} from '@/client/queries/taskMutations'

import type {Task as ITask} from '@/client/generated'
import {getHexColor, getTaskIdentifier} from '@/helpers/task'

const props = defineProps<{
	task: ITask,
	canWrite: boolean,
	hasClose: boolean,
}>()

const emit = defineEmits<{
	'update:task': [task: ITask],
	'close': [],
}>()

const router = useRouter()
const copy = useCopyToClipboard()
const {t} = useI18n({useScope: 'global'})

async function copyUrl() {
	const route = router.resolve({name: 'task.detail', query: {taskId: props.task.id}})
	const absoluteURL = new URL(route.href, window.location.href).href

	await copy(absoluteURL)
}

const updateTask = useUpdateTaskMutation()
const loading = useDelayedLoading(updateTask.isPending)

const textIdentifier = computed(() => getTaskIdentifier(props.task))

// Since loading is global state, this variable ensures we're only showing the saving icon when saving the description.
const saving = ref(false)

const showSavedMessage = ref(false)

// Track if title has unsaved changes
const titleHasChanges = ref(false)

function handleBeforeUnload(e: BeforeUnloadEvent) {
	if (titleHasChanges.value) {
		e.preventDefault()
		// Modern browsers ignore custom messages but this is still required
		e.returnValue = ''
		return ''
	}
}

onMounted(() => {
	window.addEventListener('beforeunload', handleBeforeUnload)
})

onBeforeUnmount(() => {
	window.removeEventListener('beforeunload', handleBeforeUnload)
})

// Reset titleHasChanges when the task changes
watch(() => props.task.id, () => {
	titleHasChanges.value = false
})

function handleTitleInput(event: Event) {
	const target = event.target as HTMLInputElement
	titleHasChanges.value = target.textContent !== (props.task.title ?? '')
}

async function save(element: HTMLElement) {
	const title = element.textContent ?? ''

	// An empty title would be discarded by the api, so revert and tell the user instead of failing silently.
	if (title.trim() === '') {
		element.textContent = props.task.title ?? ''
		titleHasChanges.value = false
		error({message: t('task.detail.titleRequired')})
		return
	}

	// We only want to save if the title was actually changed.
	// so we only continue if the task title changed.
	if (title === props.task.title) {
		return
	}

	try {
		saving.value = true
		const newTask = await updateTask.mutateAsync({
			...props.task,
			id: props.task.id!,
			title,
		})
		emit('update:task', newTask)
		titleHasChanges.value = false
		showSavedMessage.value = true
		setTimeout(() => {
			showSavedMessage.value = false
		}, 2000)
	} finally {
		saving.value = false
	}
}

async function cancel(element: HTMLInputElement) {
	element.textContent = props.task.title ?? ''
	titleHasChanges.value = false
	element.blur()
}
</script>

<style lang="scss" scoped>
// The id (and done pill) sit on a small line above the title at every width, instead of a big grey
// "#15" beside it on desktop competing with the title for attention.
.heading {
	display: flex;
	flex-direction: column;
	align-items: stretch;
	gap: .125rem;
	text-transform: none;
}

.title {
	margin-block-end: 0;
}

.title.input {
	// .3rem padding everywhere and a 1px border around the whole thing; pulled left by the padding so
	// the text lines up with the id and breadcrumb above it.
	font-size: 1.75rem;
	line-height: 1.25;
	min-block-size: calc(1.75rem * 1.25 + .6rem + 2px);
	margin-inline: -.3rem 0;

	@media screen and (max-width: $tablet) {
		margin: 0 -.3rem .25rem; // the title has 0.3rem padding - this make the text inside of it align with the rest
		// 1.8rem took three lines for an ordinary title on a phone.
		font-size: 1.375rem;
		min-block-size: calc(1.375rem * 1.2 + .6rem + 2px);
	}
}

.title.task-id {
	color: var(--grey-500);
	font-size: .8125rem;
	font-weight: 600;
	white-space: nowrap;
}

.color-bubble {
	block-size: .75rem;
	inline-size: .75rem;
}

// Modal renders its own fixed close button from $tablet up
.close {
	display: none;
	font-size: 1.25rem;
	line-height: 1;
	position: absolute;
	inset-inline-end: .75rem;
	inset-block-start: .75rem;
	inline-size: 2.75rem;
	block-size: 2.75rem;
	border-radius: 50%;
	color: var(--grey-700);
	background: hsla(var(--grey-500-hsl), .12);

	@media screen and (max-width: $tablet) {
		display: flex;
		align-items: center;
		justify-content: center;
	}
}

.task-properties {
	min-block-size: 1.5rem;
}
</style>
