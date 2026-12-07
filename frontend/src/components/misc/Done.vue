<template>
	<div
		v-if="isDone"
		class="is-done"
		:class="{ 'is-done--small': variant === 'small' }"
	>
		<Icon
			icon="check"
			class="is-done__icon"
		/>
		{{ $t('task.attributes.done') }}
	</div>
</template>

<script lang="ts" setup>
import Icon from '@/components/misc/Icon'

withDefaults(defineProps<{
	isDone?: boolean
	variant?: 'default' | 'small'
}>(), {
	isDone: false,
	variant: 'default',
})
</script>


<style lang="scss" scoped>
// A status, not a call to action: a soft green tint with a tick reads as "finished" without the
// solid neon block shouting louder than the task title next to it. It is read-only, so it is a
// pill rather than the round tick that toggles on cards and rows.
.is-done {
	display: inline-flex;
	align-items: center;
	gap: .3rem;
	inline-size: fit-content;
	padding: .25rem .625rem;
	border-radius: 999px;
	background: hsla(var(--success-h), var(--success-s), var(--success-l), .16);
	color: hsl(var(--success-h), 70%, 26%);
	font-size: .8125rem;
	font-weight: 600;
	line-height: 1.2;
	white-space: nowrap;

	:root.dark & {
		background: hsla(var(--success-h), var(--success-s), var(--success-l), .14);
		color: hsl(var(--success-h), 60%, 62%);
	}
}

.is-done__icon {
	font-size: .75em;
}

.is-done--small {
	padding: .125rem .5rem;
	font-size: .75rem;
}
</style>
