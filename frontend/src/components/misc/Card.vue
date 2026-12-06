<template>
	<div
		class="card"
		:class="{'has-no-shadow': !shadow}"
	>
		<header
			v-if="title !== ''"
			class="card-header"
		>
			<p class="card-header-title">
				{{ title }}
			</p>
			<BaseButton
				v-if="showClose"
				class="card-header-icon close"
				:aria-label="$t('misc.close')"
				@click="$emit('close')"
			>	
				<span class="icon">
					<Icon icon="times" />
				</span>
			</BaseButton>
		</header>
		<div
			class="card-content loader-container"
			:class="{
				'p-0': !padding,
				'is-loading': showLoading
			}"
		>
			<div :class="{'content': hasContent}">
				<slot />
			</div>
		</div>

		<footer
			v-if="$slots.footer"
			class="card-footer"
		>
			<slot name="footer" />
		</footer>
	</div>
</template>

<script setup lang="ts">
import BaseButton from '@/components/base/BaseButton.vue'
import {useDelayedLoading} from '@/composables/useDelayedLoading'

const props = withDefaults(defineProps<{
	title?: string
	padding?: boolean
	shadow?: boolean
	hasContent?: boolean
	loading?: boolean
	showClose?: boolean
}>(), {
	title: '',
	padding: true,
	shadow: true,
	hasContent: true,
	loading: false,
	showClose: false,
})

defineEmits<{
	'close': []
}>()

const showLoading = useDelayedLoading(() => props.loading)
</script>

<style lang="scss" scoped>
.card {
	background-color: var(--white);
	border-radius: 14px;
	margin-block-end: 1rem;
	border: 0;
	box-shadow: var(--surface-shadow);
	color: var(--text);
	max-inline-size: 100%;
	position: relative;

	@media print {
		box-shadow: none;
		border: none;
	}
}

.card-header {
	background-color: transparent;
	align-items: stretch;
	display: flex;
	box-shadow: none;
	border-radius: 14px 14px 0 0;
}

.card-header-title {
	align-items: center;
	color: var(--text-strong);
	display: flex;
	flex-grow: 1;
	font-size: 1rem;
	font-weight: 600;
	letter-spacing: -0.011em;
	padding: 1rem 1.25rem 0;

	&.is-centered {
		justify-content: center;
	}
}

.card-header-icon {
	align-items: center;
	cursor: pointer;
	display: flex;
	justify-content: center;
	padding: 0.75rem 1rem;
}

.card-content {
	background-color: transparent;
	padding: 1rem 1.25rem 1.25rem;

	@media screen and (max-width: $tablet) {
		padding: .875rem 1rem 1rem;
	}

	&:first-child {
		border-start-start-radius: 14px;
		border-start-end-radius: 14px;
	}

	&:last-child {
		border-end-start-radius: 14px;
		border-end-end-radius: 14px;
	}

	// Utility classes like .p-0 are defined globally with lower specificity
	// than Vue-scoped selectors; restore precedence explicitly.
	&.p-0 {
		padding: 0;
	}
}

.card-footer {
	align-items: stretch;
	background-color: var(--grey-50);
	border-block-start: 0;
	border-end-start-radius: 14px;
	border-end-end-radius: 14px;
	padding: 1rem 1.25rem;
	display: flex;
	justify-content: flex-end;
}
</style>
