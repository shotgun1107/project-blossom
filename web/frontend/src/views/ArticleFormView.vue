<script setup>
import { reactive, ref } from 'vue'
import { useRoute, useRouter } from 'vue-router'
import { categories } from '../categories'
import { useAuth } from '../stores/auth'
import { api, useAction } from '../api'
import ApiPanel from '../components/ApiPanel.vue'
import NovelPicker from '../components/NovelPicker.vue'

const { query } = useRoute()
const router = useRouter()
const auth = useAuth()
const edit = query.edit
const action = useAction()
const loaded = ref(!edit)
const form = reactive({
  title: '', content: '', category: query.ending ? 'ending' : 'review',
  visual_novel: query.novel ? Number(query.novel) : null,
  ending_record: query.ending ? Number(query.ending) : null,
  has_spoiler: !!query.ending,
})

function load() {
  action.run(async () => {
    const { data } = await api.get('articles/' + encodeURIComponent(edit) + '/')
    if (data.user !== auth.username) {
      action.error = '작성자만 수정할 수 있어요.'
      return
    }
    for (const key of Object.keys(form)) form[key] = data[key]
    loaded.value = true
  })
}

if (edit) load()

function save() {
  action.run(async () => {
    const { data } = edit
      ? await api.put('articles/' + encodeURIComponent(edit) + '/', form)
      : await api.post('articles/', form)
    router.replace('/community/' + data.id)
  })
}
</script>

<template>
  <section class="panel editor">
    <h1>{{ edit ? '게시글 수정' : '글쓰기' }}</h1>
    <form v-if="loaded" @submit.prevent="save">
      <label>분류
        <select v-model="form.category">
          <option v-for="(name, key) in categories" :key="key" :value="key">{{ name }}</option>
        </select>
      </label>
      <label>제목<input v-model.trim="form.title" required maxlength="200" placeholder="제목을 입력하세요" /></label>
      <label>내용<textarea v-model.trim="form.content" required rows="8" placeholder="감상이나 공략을 나눠 보세요"></textarea></label>
      <NovelPicker v-model="form.visual_novel" />
      <div>엔딩 기록 첨부 (선택)
        <ApiPanel path="endings/" empty="등록한 엔딩이 없어요." v-slot="{ items }">
          <select v-model="form.ending_record" aria-label="엔딩 기록 첨부">
            <option :value="null">첨부하지 않음</option>
            <option v-for="record in items" :key="record.id" :value="record.id">
              {{ record.ending_name || record.ending_code }}
            </option>
          </select>
        </ApiPanel>
      </div>
      <label class="row"><input type="checkbox" v-model="form.has_spoiler" />스포일러가 포함되어 있어요</label>
      <button :disabled="action.pending">{{ edit ? '수정 완료' : '등록' }}</button>
    </form>
    <button v-else :disabled="action.pending" @click="load">{{ action.pending ? '불러오는 중…' : '다시 시도' }}</button>
    <p v-if="action.error" role="alert">{{ action.error }}</p>
  </section>
</template>
