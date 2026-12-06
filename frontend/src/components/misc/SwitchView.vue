<template>
	<component
		:is="is"
		class="switch-view"
	>
		<slot />
	</component>
</template>

<script setup lang="ts">
import type {Component} from 'vue'

withDefaults(defineProps<{
	is?: string | Component,
}>(), {
	is: 'div',
})
</script>

<style lang="scss" scoped>
// A quiet segmented control: a light track with the active view raised on a white chip.
// The old version floated a shadowed box with a solid blue pill, which outshouted the page title.
.switch-view {
	background: hsla(var(--grey-500-hsl), .12);
	display: inline-flex;
	gap: 2px;
	border-radius: 10px;
	font-size: .8125rem;
	padding: 3px;
	max-inline-size: 100%;
}

::v-slotted(.switch-view-button) {
	padding: .3rem .75rem;
	display: block;
	white-space: nowrap;
	border-radius: 8px;
	color: var(--grey-600);
	font-weight: 500;
	transition: background-color 100ms, color 100ms;

	&:hover {
		color: var(--text-strong);
		background: hsla(var(--grey-500-hsl), .1);
	}

	&.is-active {
		color: var(--text-strong);
		background: var(--white);
		font-weight: 600;
		box-shadow: 0 1px 2px hsla(var(--grey-500-hsl), .25);
	}
}
</style>
