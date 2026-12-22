<script setup>
import { onBeforeUnmount, onMounted, ref } from 'vue'
import { CircleAlert, Download, HardDrive, LoaderCircle, Maximize, MousePointerClick, RotateCw } from '@lucide/vue'
import IntroBanner from '../components/IntroBanner.vue'
import gameFiles from '../../game-files.json'

const frame = ref(null)
const phase = ref('checking')
const error = ref('')
const downloadable = ref(false)
let controller
let timeout
let monitor

function clearTimers() {
  clearTimeout(timeout)
  clearInterval(monitor)
}

function fail(message) {
  clearTimers()
  controller.abort()
  error.value = message
  phase.value = 'failed'
}

// 없는 파일에 HTML 대체 응답을 주는 서버도 있어 형식까지 확인한다.
async function requireFile(file, signal) {
  const response = await fetch('/game/' + file, { method: 'HEAD', cache: 'no-store', signal })
  if (!response.ok || response.headers.get('content-type')?.split(';')[0] !== gameFiles[file]) {
    throw new Error(file)
  }
}

async function start() {
  phase.value = 'checking'
  controller = new AbortController()
  const { signal } = controller
  timeout = setTimeout(() => fail('게임을 불러오는 데 시간이 너무 오래 걸려요.'), 90000)
  try {
    // 일부 파일만 배포된 경우도 구분한다. 큰 팩은 iframe만 내려받는다.
    await Promise.all(['index.html', 'index.js', 'index.wasm', 'index.pck'].map(file => requireFile(file, signal)))
    if (!signal.aborted) phase.value = 'loading'
  } catch {
    if (!signal.aborted) fail('웹 게임 파일을 불러올 수 없어요.')
  }
}

function checkEngine() {
  if (phase.value !== 'loading') return
  // Godot 기본 HTML은 엔진이 시작되면 #status를 제거한다.
  const page = frame.value.contentDocument
  if (!page?.querySelector('canvas') || page.querySelector('#status-notice')?.textContent.trim()) {
    fail('게임을 시작할 수 없어요. WebGL 2를 지원하는 브라우저에서 다시 시도해 주세요.')
  } else if (!page.querySelector('#status')) {
    clearTimers()
    phase.value = 'ready'
  }
}

function onLoad() {
  if (phase.value !== 'loading') return
  clearInterval(monitor)
  monitor = setInterval(checkEngine, 500)
  checkEngine()
}

onMounted(() => {
  start()
  requireFile('ProjectBlossom.exe').then(() => { downloadable.value = true }, () => {})
})
onBeforeUnmount(() => {
  controller.abort()
  clearTimers()
})
</script>

<template>
  <IntroBanner play />
  <div class="play-layout">
    <section class="player" aria-label="웹 플레이">
      <div class="screen">
        <iframe v-if="phase === 'loading' || phase === 'ready'" ref="frame"
          src="/game/index.html" title="Project Blossom 게임" allow="autoplay; fullscreen"
          @load="onLoad" />
        <div v-else-if="phase === 'failed'" class="message" role="alert">
          <CircleAlert />
          <strong>{{ error }}</strong>
          <span>잠시 후 다시 시도하거나 Windows 실행 파일을 받아 주세요.</span>
          <button @click="start"><RotateCw />다시 시도</button>
        </div>
        <LoaderCircle v-else class="spin" aria-label="게임 파일 확인 중" />
      </div>
      <div class="toolbar row">
        <small role="status">
          <span :class="phase"></span>
          {{ phase === 'ready' ? '웹 플레이' : phase === 'failed' ? '실행 오류' : '불러오는 중…' }}
        </small>
        <button v-if="phase === 'ready' && frame?.requestFullscreen" @click="frame.requestFullscreen()">
          <Maximize />전체 화면
        </button>
      </div>
    </section>

    <aside>
      <h2>플레이 안내</h2>
      <h3><MousePointerClick />게임 조작</h3>
      <p>게임 화면을 클릭한 뒤 마우스나 방향키와 Enter로 진행하세요.</p>
      <h3><HardDrive />저장 위치</h3>
      <p>진행 기록은 이 브라우저에 저장돼요. 사이트 데이터를 지우면 기록도 사라져요.</p>
      <div class="download">
        <a v-if="downloadable" class="button" href="/game/ProjectBlossom.exe" download><Download />Windows 실행 파일 받기</a>
        <a v-else class="button" href="https://github.com/shotgun1107/project-blossom/actions/workflows/release-build.yml?query=branch%3Amain+status%3Asuccess"
          target="_blank" rel="noopener"><Download />Windows 실행 파일 받기</a>
        <p v-if="downloadable">설치 없이 받은 파일을 바로 실행하세요.</p>
        <p v-else>GitHub 로그인 후 최근 성공한 빌드의 Artifacts에서 ProjectBlossom-windows 압축 파일을 받아 풀어 주세요.</p>
      </div>
    </aside>
  </div>
</template>

<style scoped>
.play-layout { display: grid; grid-template-columns: minmax(0, 1fr) 280px; gap: 36px; margin-top: 26px; }
.player { align-self: start; border-radius: 16px; overflow: hidden; background: #261928; box-shadow: 0 10px 26px #3b1e3418; }
.screen { display: grid; place-items: center; aspect-ratio: 16 / 9; color: white; }
iframe { display: block; width: 100%; height: 100%; border: 0; }
.message { display: grid; justify-items: center; gap: 10px; padding: 24px; text-align: center; }
.message > svg { width: 32px; height: 32px; color: #ffc4cc; }
.message span { color: #ecdfea; font-size: .9rem; }
.message button { margin-top: 8px; background: #ffc4cc; color: var(--ink); }
.toolbar { min-height: 50px; justify-content: space-between; background: #352638; padding: 4px 18px; }
.toolbar small, .toolbar button { color: #fff5fa; }
.toolbar span { width: 8px; height: 8px; background: #ffb788; border-radius: 50%; }
.toolbar .ready { background: #9ed8b6; }
.toolbar .failed { background: #ff91a1; }
.toolbar button { background: transparent; padding: 5px; font-size: .84rem; }
.toolbar button:hover { color: #ffc4cc; }
h2 { margin: 2px 0 24px; }
h3 { display: flex; gap: 8px; align-items: center; margin: 18px 0 6px; font-size: 1rem; }
h3 svg { color: var(--rose); }
p { margin: 0; font-size: .92rem; }
.download { margin-top: 24px; padding-top: 24px; border-top: 1px solid var(--edge); }
.download a { width: 100%; }
.download p { margin-top: 10px; font-size: .83rem; }
@media (max-width: 950px) {
  .play-layout { grid-template-columns: minmax(0, 1fr); gap: 24px; margin-top: 18px; }
  .download a { width: auto; }
}
</style>
