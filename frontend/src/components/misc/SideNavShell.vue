<template>
	<div class="content-widescreen">
		<h1
			v-if="title"
			class="side-nav-shell__title"
		>
			{{ title }}
		</h1>
		<div class="side-nav-shell">
			<!-- Desktop: a sticky column of rounded rows. Phones: one swipeable row of chips, so the
				page content is on screen straight away instead of below fifteen links. -->
			<nav
				ref="navRef"
				class="navigation"
			>
				<ul>
					<li
						v-for="(item, index) in navigationItems"
						:key="`nav-${index}`"
					>
						<RouterLink
							v-slot="{href, navigate, isActive, isExactActive}"
							:to="{name: item.routeName}"
							custom
						>
							<a
								:href="href"
								class="navigation-link"
								:class="{'is-active': (exact ? isExactActive : isActive) || isAliasActive(item)}"
								:aria-current="((exact ? isExactActive : isActive) || isAliasActive(item)) ? 'page' : undefined"
								@click="navigate"
							>
								{{ item.title }}
							</a>
						</RouterLink>
					</li>
					<li
						v-for="({url, text}, index) in extraLinks"
						:key="`extra-${index}`"
					>
						<BaseButton
							class="navigation-link is-flex is-align-items-center"
							:href="url"
						>
							<span>
								{{ text }}
							</span>
							<span class="ml-1 has-text-grey-light is-size-7">
								<Icon
									icon="arrow-up-right-from-square"
								/>
							</span>
						</BaseButton>
					</li>
				</ul>
			</nav>
			<section class="view">
				<RouterView />
			</section>
		</div>
	</div>
</template>

<script setup lang="ts">
import {nextTick, useTemplateRef, watch} from 'vue'
import {useRoute} from 'vue-router'

import BaseButton from '@/components/base/BaseButton.vue'

export interface SideNavItem {
	title: string
	routeName: string
	activeRouteNames?: string[]
}

export interface SideNavExtraLink {
	url: string
	text: string
}

withDefaults(defineProps<{
	navigationItems: SideNavItem[]
	extraLinks?: SideNavExtraLink[]
	exact?: boolean
	title?: string
}>(), {
	extraLinks: () => [],
	exact: false,
	title: '',
})

const route = useRoute()
const navRef = useTemplateRef<HTMLElement>('navRef')

// On phones the chip row scrolls sideways; keep the current page's chip in view, including when the
// page is opened directly on a section far down the list.
watch(() => route.name, async () => {
	await nextTick()
	const active = navRef.value?.querySelector<HTMLElement>('.navigation-link.is-active')
	active?.scrollIntoView({block: 'nearest', inline: 'nearest'})
}, {immediate: true})

function isAliasActive(item: SideNavItem) {
	return item.activeRouteNames?.includes(route.name as string) ?? false
}
</script>

<style lang="scss" scoped>
.side-nav-shell__title {
	margin: .25rem 0 1rem;
	font-size: 1.75rem;
	letter-spacing: -0.02em;

	@media screen and (max-width: $tablet) {
		margin-block-end: .75rem;
		font-size: 1.375rem;
	}
}

.side-nav-shell {
	display: flex;
	align-items: flex-start;
	gap: 1.5rem;

	@media screen and (max-width: $tablet) {
		flex-direction: column;
		align-items: stretch;
		gap: .75rem;
	}
}

.navigation {
	flex: 0 0 15rem;
	position: sticky;
	inset-block-start: $navbar-height + 1.5rem;

	ul {
		margin: 0;
		padding: 0;
		list-style: none;
		display: flex;
		flex-direction: column;
		gap: 1px;
	}

	@media screen and (max-width: $tablet) {
		position: static;
		flex: none;
		// Bleed to the screen edges so the row visibly continues off-screen.
		margin-inline: -.75rem;
		overflow-x: auto;
		scrollbar-width: none;

		&::-webkit-scrollbar {
			display: none;
		}

		ul {
			flex-direction: row;
			gap: .375rem;
			padding-inline: .75rem;
			inline-size: max-content;
		}
	}
}

.navigation-link {
	display: flex;
	align-items: center;
	gap: .25rem;
	min-block-size: 2.25rem;
	padding: .375rem .75rem;
	border-radius: 8px;
	color: var(--grey-700);
	font-size: .875rem;
	font-weight: 500;
	inline-size: 100%;
	transition: background-color $transition, color $transition;

	&:hover {
		background: hsla(var(--grey-500-hsl), .1);
		color: var(--text-strong);
	}

	&.is-active {
		background: var(--white);
		color: var(--text-strong);
		font-weight: 600;
		box-shadow: var(--surface-shadow-flat);
	}

	@media screen and (max-width: $tablet) {
		white-space: nowrap;
		min-block-size: 2.5rem;
		padding-inline: .875rem;
		border-radius: 999px;
		background: hsla(var(--grey-500-hsl), .1);

		// A raised white chip barely differs from the tinted ones in dark mode; the accent tint
		// marks the current section clearly in both themes.
		&.is-active {
			background: hsla(var(--primary-hsl), .16);
			color: var(--primary);
			box-shadow: none;
		}
	}
}

.view {
	flex: 1 1 0;
	min-inline-size: 0;
}
</style>
