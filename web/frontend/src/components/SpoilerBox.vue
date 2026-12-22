<script setup>
import { ref } from 'vue'
import { EyeOff } from '@lucide/vue'

defineProps({ hidden: Boolean })
const open = ref(false)
</script>

<template>
  <details v-if="hidden" @toggle="open = $event.target.open">
    <summary><EyeOff /> 스포일러 {{ open ? '접기' : '보기' }}</summary>
    <slot v-if="open" />
  </details>
  <slot v-else />
</template>
