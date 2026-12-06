<template>
	<div class="home">
		<!-- Left-aligned page header: today's date for orientation, the greeting as the page title.
			Centred headings in a tool you scan every day pull the eye away from the content. -->
		<header class="home__header">
			<p class="home__date">
				{{ today }}
			</p>
			<h1
				v-if="salutation"
				class="home__greeting"
			>
				{{ salutation }}
			</h1>
		</header>

		<Message
			v-if="deletionScheduledAt !== null"
			variant="danger"
			class="mbe-4"
		>
			{{
				$t('user.deletion.scheduled', {
					date: formatDisplayDate(deletionScheduledAt),
					dateSince: formatDateSince(deletionScheduledAt),
				})
			}}
			<RouterLink :to="{name: 'user.settings.deletion'}">
				{{ $t('user.deletion.scheduledCancel') }}
			</RouterLink>
		</Message>
		<AddTask
			class="home__add-task"
			@tasksAdded="updateTaskKey"
		/>
		<ImportHint v-if="tasksLoaded" />
		<section
			v-if="authStore.settings.frontend_settings.show_last_viewed !== false && projectHistory.length > 0"
			class="home__section home__last-viewed"
		>
			<h2 class="home__section-title">
				{{ $t('home.lastViewed') }}
			</h2>
			<ProjectCardGrid
				v-cy="'projectCardGrid'"
				:projects="projectHistory"
				:show-even-number-of-projects="true"
			/>
		</section>
		<ShowTasks
			v-if="projectList.hasProjects"
			:key="showTasksKey"
			:label-ids="labelIds"
			class="home__section"
			@tasksLoaded="tasksLoaded = true"
			@clearLabelFilter="handleClearLabelFilter"
		/>
	</div>
</template>

<script lang="ts" setup>
import {ref, computed, watch} from 'vue'
import {useI18n} from 'vue-i18n'
import {useRoute, useRouter} from 'vue-router'

import Message from '@/components/misc/Message.vue'
import ShowTasks from '@/views/tasks/ShowTasks.vue'
import ProjectCardGrid from '@/components/project/partials/ProjectCardGrid.vue'
import AddTask from '@/components/tasks/AddTask.vue'
import ImportHint from '@/components/home/ImportHint.vue'

import {getHistory} from '@/modules/projectHistory'
import {parseDateOrNull} from '@/helpers/parseDateOrNull'
import {parseQuickAddPrefill, QUICK_ADD_PREFILL_PARAMS} from '@/helpers/quickAddPrefill'
import {formatDateSince, formatDisplayDate} from '@/helpers/time/formatDate'
import {useDaytimeSalutation} from '@/composables/useDaytimeSalutation'

import {useProjects} from '@/composables/useProjects'
import {useAuthStore} from '@/stores/auth'
import {useBaseStore} from '@/stores/base'

const salutation = useDaytimeSalutation()

const {locale} = useI18n({useScope: 'global'})
// "Sunday, 6 December": orientation for a page you open first thing.
const today = computed(() => new Date().toLocaleDateString(locale.value, {weekday: 'long', day: 'numeric', month: 'long'}))

const authStore = useAuthStore()
const projectList = useProjects()
const route = useRoute()
const router = useRouter()
const baseStore = useBaseStore()

watch(() => route.query, query => {
	const prefill = parseQuickAddPrefill(query)
	if (prefill === null) {
		return
	}
	baseStore.setQuickActionsActive(true, prefill)
	// Stripped so a reload doesn't open the dialog again.
	const rest = {...query}
	QUICK_ADD_PREFILL_PARAMS.forEach(param => delete rest[param])
	router.replace({name: 'home', query: rest})
}, {immediate: true})

const projectHistory = computed(() => {
	// If we don't check this, it tries to load the project background right after logging out	
	if(!authStore.authenticated) {
		return []
	}
	
	return getHistory()
		.map(l => projectList.projects[l.id])
		.filter(l => Boolean(l))
})

const tasksLoaded = ref(false)

const deletionScheduledAt = computed(() => parseDateOrNull(authStore.info?.deletion_scheduled_at))

// Extract label IDs from query parameter
const labelIds = computed(() => {
	const labelsParam = route.query.labels
	if (!labelsParam) {
		return undefined
	}
	return Array.isArray(labelsParam) ? labelsParam.filter((id): id is string => id !== null) : [labelsParam]
})

// This is to reload the tasks list after adding a new task through the global task add.
// FIXME: Should use pinia (somehow?)
const showTasksKey = ref(0)

function updateTaskKey() {
	showTasksKey.value++
}

function handleClearLabelFilter() {
	const query = {...route.query}
	delete query.labels
	router.push({
		name: route.name as string,
		query,
	})
}
</script>

<style scoped lang="scss">
.home {
	max-inline-size: 56rem;
	margin-inline: auto;
	padding-block-end: 3rem;
}

.home__header {
	margin-block: .5rem 1.25rem;

	@media screen and (max-width: $tablet) {
		margin-block: 0 1rem;
	}
}

.home__date {
	margin: 0;
	color: var(--grey-500);
	font-size: .875rem;
	font-weight: 600;
}

.home__greeting {
	margin: .125rem 0 0;
	font-size: 1.875rem;
	line-height: 1.2;
	letter-spacing: -0.02em;

	@media screen and (max-width: $tablet) {
		font-size: 1.375rem;
	}
}

// Input and button as one matched pair: same height and corners, no floating shadow on the button.
.home__add-task {
	:deep(.add-task-textarea) {
		min-block-size: 2.75rem;
		border-radius: 12px;
		box-shadow: var(--surface-shadow-flat);
	}

	:deep(.add-task-button) {
		min-inline-size: 2.75rem;
		border-radius: 12px;
		box-shadow: none;
	}
}

.home__section {
	margin-block-start: 2rem;
}

.home__section-title {
	margin: 0 0 .75rem;
	font-size: 1rem;
	color: var(--text-strong);
}

// Recently opened projects are a shortcut row, not a showcase: short cards with a two-line title.
.home__last-viewed {
	:deep(.project-grid) {
		--project-grid-item-height: 5rem;
		--project-grid-gap: .625rem;

		// Phones: one swipeable row instead of a two-column wall of tall cards.
		@media screen and (max-width: $tablet) {
			display: grid;
			grid-auto-flow: column;
			grid-template-columns: none;
			grid-auto-columns: 9.5rem;
			overflow-x: auto;
			scroll-snap-type: x mandatory;
			scrollbar-width: none;
			// Bleed to the screen edges so the row visibly continues off-screen.
			margin-inline: -.75rem;
			padding-inline: .75rem;
			scroll-padding-inline: .75rem;

			&::-webkit-scrollbar {
				display: none;
			}

			> .project-grid-item {
				scroll-snap-align: start;
			}
		}
	}

	:deep(.project-card) {
		--project-card-padding: .75rem;
	}

	:deep(.project-title) {
		font-size: .9375rem;
		max-block-size: none;
		-webkit-line-clamp: 2;
	}

	// Favourite and settings buttons can't hide behind hover on touch screens, and on a 5rem
	// shortcut card they crowd out the name. They stay on the Projects page.
	@media (pointer: coarse) {
		:deep(.project-actions) {
			display: none;
		}
	}
}
</style>
