<template>
	<div
		v-cy="'projects-list'"
		class="projects-page loader-container"
		:class="{'is-loading': loading}"
	>
		<!-- A real page heading with the primary action beside it. The old header was a checkbox and
			two identical blue buttons (stacked full-width on phones) with no title at all. -->
		<header class="project-header">
			<h1 class="projects-page__title">
				{{ $t('project.projects') }}
				<span class="projects-page__count">{{ projects.length }}</span>
			</h1>
			<div class="action-buttons">
				<XButton
					variant="secondary"
					:shadow="false"
					class="projects-page__secondary"
					:to="{name: 'filters.create'}"
					icon="filter"
				>
					{{ $t('filters.create.title') }}
				</XButton>
				<XButton
					v-cy="'new-project'"
					:shadow="false"
					class="projects-page__primary"
					:to="{name: 'project.create'}"
					icon="plus"
				>
					{{ $t('project.create.header') }}
				</XButton>
			</div>
		</header>

		<FancyCheckbox
			v-model="showArchived"
			v-cy="'show-archived-check'"
			class="projects-page__archived"
		>
			{{ $t('project.showArchived') }}
		</FancyCheckbox>

		<ProjectCardGrid
			:projects="projects"
			:show-archived="showArchived"
		/>
	</div>
</template>

<script setup lang="ts">
import {computed} from 'vue'
import {useI18n} from 'vue-i18n'

import FancyCheckbox from '@/components/input/FancyCheckbox.vue'
import ProjectCardGrid from '@/components/project/partials/ProjectCardGrid.vue'

import {useTitle} from '@/composables/useTitle'
import {useStorage} from '@vueuse/core'

import {useProjects} from '@/composables/useProjects'
import {useDelayedLoading} from '@/composables/useDelayedLoading'

const {t} = useI18n()
const projectList = useProjects()

// 'project.title' is the form-field label "Title"; this page is the project list.
useTitle(() => t('project.projects'))
const showArchived = useStorage('showArchived', false)

const loading = useDelayedLoading(() => projectList.isLoading)
const projects = computed(() => {
	return showArchived.value
		? projectList.projectsArray
		: projectList.projectsArray.filter(({is_archived}) => !is_archived)
})
</script>

<style lang="scss" scoped>
.projects-page {
	max-inline-size: 72rem;
	margin-inline: auto;
	padding-block-end: 3rem;
}

.project-header {
	display: flex;
	justify-content: space-between;
	align-items: center;
	flex-wrap: wrap;
	gap: .75rem 1rem;
	margin-block: .25rem .5rem;
}

.projects-page__title {
	display: flex;
	align-items: baseline;
	gap: .5rem;
	margin: 0;
	font-size: 1.75rem;
	letter-spacing: -0.02em;

	@media screen and (max-width: $tablet) {
		font-size: 1.375rem;
	}
}

.projects-page__count {
	color: var(--grey-500);
	font-size: 1rem;
	font-weight: 500;
}

.action-buttons {
	display: flex;
	gap: .5rem;

	.button {
		min-block-size: 2.5rem;
		padding-inline: .875rem;
		border-radius: 10px;
	}
}

.projects-page__secondary {
	background: hsla(var(--grey-500-hsl), .12) !important;
	color: var(--text-strong) !important;

	&:hover {
		background: hsla(var(--grey-500-hsl), .2) !important;
	}

	// On phones the less-used action keeps only its icon so both fit beside the title.
	@media screen and (max-width: $tablet) {
		padding-inline: .625rem !important;

		:deep(.icon) {
			margin: 0 !important;
		}

		:deep(.icon + span) {
			position: absolute;
			inline-size: 1px;
			block-size: 1px;
			overflow: hidden;
			clip-path: inset(50%);
			white-space: nowrap;
		}
	}
}

.projects-page__archived {
	margin-block-end: 1rem;
}

// Denser grid: cards are a way to pick a project, not posters. Two per row on phones.
:deep(.project-grid) {
	--project-grid-item-height: 7rem;
	--project-grid-gap: .75rem;
	grid-template-columns: repeat(auto-fill, minmax(13rem, 1fr));

	@media screen and (max-width: $tablet) {
		--project-grid-item-height: 6rem;
		--project-grid-gap: .625rem;
		grid-template-columns: repeat(2, minmax(0, 1fr));
	}
}

:deep(.project-card) {
	--project-card-padding: .875rem;
}

:deep(.project-title) {
	font-size: 1rem;
	max-block-size: none;
	-webkit-line-clamp: 2;

	@media screen and (max-width: $tablet) {
		font-size: .9375rem;
	}
}
</style>
