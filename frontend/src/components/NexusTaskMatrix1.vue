<template>
  <div class="flex h-viewport w-full bg-void text-display font-sans overflow-hidden" @drop="handleGlobalDrop" @dragover.prevent>

    <!-- 启动加载遮罩：数据载入、目标页就绪前覆盖全屏，避免刷新时闪一下空白或默认/种子文档 -->
    <div v-if="showOverlay" data-booting="1" class="fixed inset-0 z-[200] flex flex-col items-center justify-center bg-void gap-3">
      <span class="w-2.5 h-2.5 bg-accent rounded-sm shadow-[0_0_10px_rgba(0,240,255,0.7)] animate-pulse"></span>
      <span class="font-['Rajdhani',sans-serif] font-bold tracking-widest text-dim text-sm">NEXUS MATRIX</span>
    </div>

    <!-- 左侧边栏 / 移动端「文档列表页」
         桌面端(md: ≥768px)：常驻分栏侧边栏。
         移动端(<768px)：作为独立的全屏「列表页」，与内容页互斥显示（Notion 式页面栈），
         不再用左侧浮层抽屉。内容页通过顶部返回箭头 / 系统返回键切回本列表页。 -->
    <aside v-show="!isMobile || mobileView === 'list'"
           class="bg-surface border-r border-line flex flex-col shrink-0 md:relative md:inset-auto md:z-10"
           :class="isMobile && mobileView === 'list' ? 'fixed inset-y-0 left-0 z-50 w-full max-w-full' : ''"
           :style="isMobile ? undefined : { width: sidebarWidth + 'px' }">
      <!-- pt-safe：原生壳边到边时抽屉从状态栏底下开始，头部避开状态栏；
           非边到边时 env() 恒为 0，无副作用。h-14 改 min-h-14 防止 padding 撑破固定高 -->
      <div class="min-h-14 pt-safe px-4 flex items-center justify-between border-b border-line shadow-sm shrink-0">
        <div class="flex items-center gap-2">
          <span class="w-2 h-2 bg-accent rounded-sm shadow-[0_0_8px_rgba(0,240,255,0.6)] animate-pulse"></span>
          <span class="font-['Rajdhani',sans-serif] font-bold tracking-widest text-display text-sm">NEXUS MATRIX</span>
        </div>
        <div class="flex items-center gap-1">
        <!-- 同步状态指示：点击可手动重试（后端离线时不再无限自动重连） -->
        <button class="flex items-center gap-1 cursor-pointer hover:opacity-80 transition-opacity"
                :title="syncStatus === 'online' ? `已同步 · 在线设备 ${onlineDevices}` : (syncStatus === 'connecting' ? '正在连接后端…' : '纯本地模式（数据已存本机）· 点击重试连接')"
                @click="onSyncIndicatorClick">
          <span class="w-1.5 h-1.5 rounded-full transition-colors"
                :class="syncStatus === 'online' ? 'bg-accent shadow-[0_0_6px_rgba(0,240,255,0.8)]' : (syncStatus === 'connecting' ? 'bg-warn' : 'bg-dim')"></span>
          <span class="text-[10px] font-['JetBrains_Mono',monospace] text-dim uppercase">
            {{ syncStatus === 'online' ? 'SYNC' : (syncStatus === 'connecting' ? 'LINK' : 'LOCAL') }}
          </span>
        </button>
        <!-- 设置入口（2026-10-17）：原生底部 Tab 已移除，设置能力收回 Web 侧。
             位置遵循 Notion 移动端的惯例——全局操作在侧边栏右上角，
             页面级操作在内容页的「···」里。触摸目标 44px。 -->
        <button class="w-11 h-11 md:w-8 md:h-8 flex items-center justify-center rounded-sm text-dim hover:text-accent hover:bg-panel active:text-accent transition-colors"
                @click="openSettings($event)"
                title="设置" aria-label="设置">
          <svg width="18" height="18" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
            <circle cx="12" cy="12" r="3"></circle>
            <path d="M19.4 15a1.65 1.65 0 0 0 .33 1.82l.06.06a2 2 0 0 1 0 2.83 2 2 0 0 1-2.83 0l-.06-.06a1.65 1.65 0 0 0-1.82-.33 1.65 1.65 0 0 0-1 1.51V21a2 2 0 0 1-2 2 2 2 0 0 1-2-2v-.09A1.65 1.65 0 0 0 9 19.4a1.65 1.65 0 0 0-1.82.33l-.06.06a2 2 0 0 1-2.83 0 2 2 0 0 1 0-2.83l.06-.06a1.65 1.65 0 0 0 .33-1.82 1.65 1.65 0 0 0-1.51-1H3a2 2 0 0 1-2-2 2 2 0 0 1 2-2h.09A1.65 1.65 0 0 0 4.6 9a1.65 1.65 0 0 0-.33-1.82l-.06-.06a2 2 0 0 1 0-2.83 2 2 0 0 1 2.83 0l.06.06a1.65 1.65 0 0 0 1.82.33H9a1.65 1.65 0 0 0 1-1.51V3a2 2 0 0 1 2-2 2 2 0 0 1 2 2v.09a1.65 1.65 0 0 0 1 1.51 1.65 1.65 0 0 0 1.82-.33l.06-.06a2 2 0 0 1 2.83 0 2 2 0 0 1 0 2.83l-.06.06a1.65 1.65 0 0 0-.33 1.82V9a1.65 1.65 0 0 0 1.51 1H21a2 2 0 0 1 2 2 2 2 0 0 1-2 2h-.09a1.65 1.65 0 0 0-1.51 1z"></path>
          </svg>
        </button>
        </div>
      </div>

      <!-- 全局搜索：匹配页面标题与正文，点击结果直接跳转 -->
      <div class="px-2 pb-2 shrink-0 border-b border-line">
        <div class="relative">
          <svg class="absolute left-2 top-1/2 -translate-y-1/2 w-4 h-4 text-dim pointer-events-none" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><circle cx="11" cy="11" r="8"></circle><line x1="21" y1="21" x2="16.65" y2="16.65"></line></svg>
          <input v-model="searchQuery" type="text" placeholder="搜索标题或正文…  (Ctrl+Shift+F)"
                 class="w-full bg-void border border-line focus:border-accent outline-none pl-7 pr-2 py-1.5 text-sm text-display rounded-sm transition-colors placeholder:text-dim/60" />
          <button v-if="searchQuery" @click="searchQuery = ''" class="absolute right-1.5 top-1/2 -translate-y-1/2 text-dim hover:text-display transition-colors" title="清空">
            <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
          </button>
        </div>
        <!-- 搜索结果 -->
        <div v-if="searchQuery.trim()" class="mt-2 max-h-[280px] overflow-y-auto custom-scrollbar space-y-0.5">
          <div v-if="searchResults.length === 0" class="text-xs text-dim py-3 text-center">无匹配结果</div>
          <div v-for="r in searchResults" :key="'sr-'+r.page.id"
               @click="selectPage(r.page.id); searchQuery = ''"
               class="px-2 py-1.5 rounded-sm cursor-pointer transition-colors hover:bg-panel/60 group">
            <div class="flex items-center gap-1.5 text-sm text-display truncate">
              <span v-if="r.page.icon" class="shrink-0">{{ r.page.icon }}</span>
              <svg v-else class="w-3.5 h-3.5 shrink-0 text-dim" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline></svg>
              <!-- 标题命中时 snippet 就是带高亮的标题，直接渲染，不再重复显示纯文本标题 -->
              <span v-if="r.isTitleHit" class="truncate" v-html="r.snippet"></span>
              <span v-else class="truncate">{{ r.page.title || '无标题' }}</span>
            </div>
            <div v-if="!r.isTitleHit && r.snippet" class="text-xs text-dim truncate pl-5 mt-0.5" v-html="r.snippet"></div>
          </div>
        </div>
      </div>

      <div ref="listScrollRef" @scroll.passive="onListScroll" class="flex-1 py-4 space-y-6 sidebar-scroll" :class="overlayOpen ? 'overflow-hidden' : 'overflow-y-auto'">
        <!-- 最近访问（Notion 的 Recent）：本地记录、按访问倒序 -->
        <div v-if="recentPages.length > 0">
          <div class="text-[11px] font-['JetBrains_Mono',monospace] text-dim mb-1 px-4 uppercase tracking-wider font-bold">最近</div>
          <div class="space-y-0.5 px-2">
            <div v-for="page in recentPages" :key="'recent-'+page.id"
                 @click="selectPage(page.id)"
                 class="group flex items-center justify-between px-2 py-1.5 rounded-md cursor-pointer transition-colors"
                 :class="activePageId === page.id ? 'bg-panel text-accent' : 'text-dim hover:bg-panel/50'">
              <div class="flex items-center gap-2 truncate">
                <span v-if="page.icon" class="shrink-0">{{ page.icon }}</span>
                <svg v-else class="w-4 h-4 shrink-0 text-dim" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><circle cx="12" cy="12" r="10"></circle><polyline points="12 6 12 12 16 14"></polyline></svg>
                <span class="text-sm truncate font-medium">{{ page.title || '无标题' }}</span>
              </div>
            </div>
          </div>
        </div>

        <!-- 收藏的子程序 -->
        <div v-if="favoritePages.length > 0">
          <div class="text-[11px] font-['JetBrains_Mono',monospace] text-dim mb-1 px-4 uppercase tracking-wider font-bold">最爱</div>
          <div class="space-y-0.5 px-2">
            <div v-for="page in favoritePages" :key="'fav-'+page.id"
                 @click="selectPage(page.id)"
                 class="group flex items-center justify-between px-2 py-1.5 rounded-md cursor-pointer transition-colors"
                 :class="activePageId === page.id ? 'bg-panel text-accent' : 'text-dim hover:bg-panel/50'">
              <div class="flex items-center gap-2 truncate">
                <svg class="w-4 h-4 shrink-0 text-warn" fill="currentColor" viewBox="0 0 24 24" stroke="none"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"></polygon></svg>
                <span class="text-sm truncate font-medium">{{ page.title || '无标题' }}</span>
              </div>
            </div>
          </div>
        </div>

        <!-- 模板区（isTemplate 页从私人空间树隐藏，收在这里；点 + 用模板新建页面） -->
        <div v-if="templatePages.length > 0">
          <div class="text-[11px] font-['JetBrains_Mono',monospace] text-dim mb-1 px-4 uppercase tracking-wider font-bold">模板</div>
          <div class="space-y-0.5 px-2">
            <div v-for="tpl in templatePages" :key="'tpl-'+tpl.id" class="group flex items-center justify-between px-2 py-1.5 rounded-md hover:bg-panel/50">
              <div class="flex items-center gap-2 truncate cursor-pointer" @click="createFromTemplate(tpl.id)">
                <span v-if="tpl.icon" class="shrink-0">{{ tpl.icon }}</span>
                <svg v-else class="w-4 h-4 shrink-0 text-dim" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline></svg>
                <span class="text-sm truncate font-medium text-muted">{{ tpl.title || '无标题' }}</span>
              </div>
              <div class="flex items-center gap-0.5 shrink-0 opacity-100 md:opacity-0 md:group-hover:opacity-100 transition-opacity">
                <button @click.stop="createFromTemplate(tpl.id)" class="p-2.5 md:p-1 text-dim active:text-accent transition-colors" title="使用模板新建页面">
                  <svg class="w-4 h-4 md:w-3.5 md:h-3.5" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="12" y1="5" x2="12" y2="19"></line><line x1="5" y1="12" x2="19" y2="12"></line></svg>
                </button>
                <button @click.stop="unmakeTemplate(tpl.id)" class="p-2.5 md:p-1 text-dim active:text-display transition-colors" title="取消模板（恢复为普通页面）">
                  <svg class="w-4 h-4 md:w-3.5 md:h-3.5" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
                </button>
              </div>
            </div>
          </div>
        </div>

        <!-- 私人空间树状视图 -->
        <div>
          <div class="flex items-center justify-between text-[11px] font-['JetBrains_Mono',monospace] text-dim mb-1 px-4 uppercase tracking-wider font-bold group">
            <span>私人</span>
            <!-- 新建根页面：桌面端 hover 才浮出；触屏无 hover，必须常驻可见 -->
            <button @click="createPage(null)" class="opacity-100 md:opacity-0 md:group-hover:opacity-100 active:text-accent transition-all p-2 md:p-0 -mr-2 md:mr-0" title="新建根页面" aria-label="新建根页面">
              <svg class="w-4 h-4" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="12" y1="5" x2="12" y2="19"></line><line x1="5" y1="12" x2="19" y2="12"></line></svg>
            </button>
          </div>
          
          <div class="space-y-0.5 px-2">
            <div v-for="page in visiblePages" :key="page.id" :data-page-node="page.id"
                 @click="isCoarsePointer ? undefined : selectPage(page.id)"
                 :style="{ paddingLeft: `${page.depth * 0.75 + 0.25}rem` }"
                 class="group relative flex items-center justify-between py-1.5 pr-2 rounded-md cursor-pointer transition-colors"
                 :class="[
                   activePageId === page.id ? 'bg-panel text-accent' : 'text-dim hover:bg-panel/50',
                   // 刚导入进来的页面：短暂高亮，让人一眼看到新内容落在哪
                   highlightPageIds.has(page.id) ? 'ring-1 ring-accent/60 bg-accent/10' : '',
                   draggedPageId === page.id ? 'opacity-40' : '',
                   dragOverPageId === page.id && pageDropPosition === 'top' ? 'shadow-[inset_0_2px_0_0_var(--cyan-glow)] bg-panel/60' : '',
                   dragOverPageId === page.id && pageDropPosition === 'bottom' ? 'shadow-[inset_0_-2px_0_0_var(--cyan-glow)] bg-panel/60' : '',
                   dragOverPageId === page.id && pageDropPosition === 'child' ? 'ring-1 ring-accent/70 bg-accent/10' : '',
                 ]"
                 :draggable="!isCoarsePointer"
                 @dragstart="onPageDragStart($event, page)"
                 @dragover.prevent="onPageDragOver($event, page)"
                 @dragleave="onPageDragLeave(page)"
                 @drop.prevent="onPageDrop($event, page)"
                 @dragend="resetPageDrag"
                 @touchstart.stop="onPageHandleTouchStart(page, $event)">
              
              <div class="flex items-center gap-1.5 flex-1 min-w-0 truncate">
                <button @click.stop="toggleExpand(page.id)" class="w-8 h-8 md:w-5 md:h-5 flex items-center justify-center shrink-0 active:bg-panel rounded text-dim transition-colors" aria-label="展开或折叠子页面">
                  <svg v-if="page.hasChildren" class="w-3 h-3 transition-transform duration-200" :class="{'rotate-90': page.isExpanded}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3"><polyline points="9 18 15 12 9 6"></polyline></svg>
                  <div v-else class="w-3 h-3"></div> 
                </button>
                <!-- 文档图标：有图标显示 emoji，无图标显示默认文件图标。
                     点击即可设置（对齐 Notion：图标是页面的第一公民） -->
                <span class="w-4 h-4 flex items-center justify-center shrink-0 text-[15px] leading-none cursor-pointer rounded-sm hover:bg-panel transition-colors"
                      :class="page.icon ? '' : 'text-dim'"
                      :title="page.icon ? `图标：${page.icon}（点击修改）` : '点击设置文档图标'"
                      @click.stop="openIconPicker(page.id, $event)">
                  <template v-if="page.icon">{{ page.icon }}</template>
                  <svg v-else class="w-4 h-4 opacity-70" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline></svg>
                </span>
                <input v-if="renamingPageId === page.id"
                       class="page-rename-input flex-1 min-w-0 bg-void border border-accent outline-none px-1 py-0.5 text-sm text-display rounded-sm"
                       v-model="renameDraft"
                       @click.stop
                       @keydown.enter.prevent="commitRename"
                       @keydown.esc.prevent="cancelRename"
                       @blur="commitRename" />
                <span v-else class="text-sm truncate font-medium">{{ page.title || '无标题' }}</span>
              </div>
              
              <!-- 行内操作：对齐 Notion——桌面端默认 **不占位**（标题吃满整行宽度），
                   仅当鼠标 hover 到该行时才浮出「＋ 新建子页面」「⋯ 页面选项」，
                   这样光标在右侧正文时侧栏没有悬空按钮与空白带，观感更聚焦内容、
                   中间分界线也更贴合文本。收藏 / 重命名 / 复制 / 删除等收进 ⋯ 菜单。
                   触屏无 hover，仍常驻可见以保证可达。 -->
              <div class="flex items-center gap-0.5 shrink-0"
                   :class="isCoarsePointer ? '' : 'md:hidden md:group-hover:flex'">
                <button @click.stop="createPage(page.id)" class="p-2.5 md:p-1 text-dim hover:text-accent active:text-accent transition-colors" title="新建子页面" aria-label="新建子页面">
                  <svg class="w-4 h-4 md:w-3.5 md:h-3.5" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="12" y1="5" x2="12" y2="19"></line><line x1="5" y1="12" x2="19" y2="12"></line></svg>
                </button>
                <button @click.stop="openSidebarMenu(page.id, $event)" class="p-2.5 md:p-1 text-dim hover:text-display active:text-display transition-colors" title="页面选项" aria-label="页面选项">
                  <svg class="w-4 h-4 md:w-3.5 md:h-3.5" viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="1.7"></circle><circle cx="12" cy="12" r="1.7"></circle><circle cx="19" cy="12" r="1.7"></circle></svg>
                </button>
              </div>
            </div>
          </div>
        </div>
      </div>

      <!-- 回收站入口（aside 底部固定）：已删除页面可在此恢复或彻底删除 -->
      <button @click="openTrash"
              class="shrink-0 mx-2 mb-2 px-3 py-2 flex items-center justify-between rounded-md text-dim hover:bg-panel hover:text-display transition-colors border-t border-line"
              title="回收站">
        <span class="flex items-center gap-2 text-sm">
          <svg class="w-4 h-4" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><polyline points="3 6 5 6 21 6"></polyline><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"></path></svg>
          回收站
        </span>
        <span v-if="trashedPages.length" class="text-[10px] font-['JetBrains_Mono',monospace] text-dim">{{ trashedPages.length }}</span>
      </button>
      <!-- 侧边栏宽度拖拽条（对齐 Notion：侧边栏可拖拽调宽，宽度会记住） -->
      <div v-if="!isMobile"
           class="absolute right-0 top-0 h-full w-1 cursor-col-resize z-30 transition-colors hover:bg-accent/50"
           :class="resizingSidebar ? 'bg-accent/70' : ''"
           @mousedown="startSidebarResize"
           title="拖拽调整侧边栏宽度"></div>

      <!-- 页面选项菜单（对齐 Notion 的「⋯」）：点行内 ⋯ 弹出；点遮罩或 Esc 关闭 -->
      <template v-if="sidebarMenu">
        <div class="fixed inset-0 z-[120]" @click="closeSidebarMenu"></div>
        <div class="fixed z-[121] w-[236px] bg-void border border-line rounded-md shadow-2xl py-1 text-sm"
             :style="sidebarMenuStyle">
          <div class="px-3 py-1 text-[11px] font-['JetBrains_Mono',monospace] uppercase tracking-wider text-dim font-bold">页面</div>
          <button class="w-full flex items-center gap-2 px-3 py-1.5 text-left text-display hover:bg-panel transition-colors" @click="menuToggleFavorite">
            <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" :fill="sidebarMenuPage?.isFavorite ? 'currentColor' : 'none'" :class="sidebarMenuPage?.isFavorite ? 'text-warn' : 'text-dim'" stroke="currentColor" stroke-width="2"><polygon points="12 2 15.09 8.26 22 9.27 17 14.14 18.18 21.02 12 17.77 5.82 21.02 7 14.14 2 9.27 8.91 8.26 12 2"></polygon></svg>
            {{ sidebarMenuPage?.isFavorite ? '从最爱中移除' : '添加为最爱' }}
          </button>
          <button class="w-full flex items-center gap-2 px-3 py-1.5 text-left text-display hover:bg-panel transition-colors" @click="menuCopyLink">
            <svg class="w-4 h-4 shrink-0 text-dim" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M10 13a5 5 0 0 0 7.07 0l3-3a5 5 0 0 0-7.07-7.07l-1.5 1.5"></path><path d="M14 11a5 5 0 0 0-7.07 0l-3 3a5 5 0 0 0 7.07 7.07l1.5-1.5"></path></svg>
            拷贝链接
          </button>
          <button class="w-full flex items-center gap-2 px-3 py-1.5 text-left text-display hover:bg-panel transition-colors" @click="menuDuplicate">
            <svg class="w-4 h-4 shrink-0 text-dim" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><rect x="9" y="9" width="12" height="12" rx="2"></rect><path d="M5 15V5a2 2 0 0 1 2-2h10"></path></svg>
            创建副本
          </button>
          <button class="w-full flex items-center gap-2 px-3 py-1.5 text-left text-display hover:bg-panel transition-colors" @click="menuRename">
            <svg class="w-4 h-4 shrink-0 text-dim" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M12 20h9"></path><path d="M16.5 3.5a2.12 2.12 0 0 1 3 3L7 19l-4 1 1-4z"></path></svg>
            重命名
          </button>
          <button class="w-full flex items-center gap-2 px-3 py-1.5 text-left text-display hover:bg-panel transition-colors" @click="menuOpenNewTab">
            <svg class="w-4 h-4 shrink-0 text-dim" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M18 13v6a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2V8a2 2 0 0 1 2-2h6"></path><polyline points="15 3 21 3 21 9"></polyline><line x1="10" y1="14" x2="21" y2="3"></line></svg>
            在新标签页打开
          </button>
          <div class="my-1 border-t border-line"></div>
          <button class="w-full flex items-center gap-2 px-3 py-1.5 text-left text-danger hover:bg-danger/10 transition-colors" @click="menuTrash">
            <svg class="w-4 h-4 shrink-0" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><polyline points="3 6 5 6 21 6"></polyline><path d="M19 6v14a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V6m3 0V4a2 2 0 0 1 2-2h4a2 2 0 0 1 2 2v2"></path></svg>
            移至垃圾箱
          </button>
          <div v-if="sidebarMenuPage?.updatedAt" class="px-3 pt-2 pb-1 mt-1 text-[10px] text-dim border-t border-line">
            上次编辑：{{ new Date(sidebarMenuPage.updatedAt).toLocaleString() }}
          </div>
        </div>
      </template>
    </aside>

    <!-- 右侧主编辑区：页面切换微动画（与原生 Tab 节奏一致的淡入+轻微上移，150ms） -->
    <Transition name="page-fade" mode="out-in">
    <main class="flex-1 relative custom-scrollbar flex flex-col" :class="overlayOpen ? 'overflow-hidden' : 'overflow-y-auto'" :key="activePage ? activePage.id : 'none'" v-if="activePage && (!isMobile || mobileView === 'content')" :ref="onMainRef" @scroll="onEditorScroll" @dragover.prevent="onMainDragOver" @touchstart.passive="onEditorTouchStart" @touchmove.passive="onEditorTouchMove" @touchend.passive="onEditorTouchEnd" @touchcancel.passive="onEditorTouchEnd" @contextmenu="onEditorContextMenu">
      <div class="w-full h-1 bg-accent shadow-[0_0_10px_rgba(0,240,255,0.4)] shrink-0"></div>

      <!-- 页眉封面（Notion 的 Cover）：全出血，位于内容列之外、标题之上。
           高度按图片自然比例自适应（clamp 200~420px），而非固定 240px ——
           固定高度 + 宽横幅会让竖构图人像只剩头部（实测 1000×240 ≈ 4.2:1，宽屏 6~7:1）。
           交互：无封面时点「添加封面」直接从图库随机加一张；已有封面时点击图片
           才浮出组合按键（更改 / 调整位置 / 移除），点「更改」才打开设置面板。 -->
      <div v-if="activePage.cover" class="page-cover relative shrink-0 overflow-hidden select-none"
           :style="{ height: `${coverHeight}px` }"
           :class="coverRepositioning ? (coverDragging ? 'cursor-grabbing' : 'cursor-grab') : 'cursor-default'"
           @mousedown="onCoverPointerDown($event)"
           @touchstart.stop="onCoverPointerDown($event)">
        <div class="w-full h-full" :class="coverDragging ? '' : 'transition-[background-position] duration-100'"
             :style="coverStyle(activePage.cover)"></div>
        <!-- pt-safe：封面全出血延伸到状态栏下时，操作条避开状态栏 -->
        <div class="cover-action-bar absolute top-3 right-4 pt-safe flex items-center gap-1.5 transition-opacity z-10"
             :class="coverActionsVisible || coverRepositioning ? 'opacity-100' : 'opacity-0 pointer-events-none'">
          <template v-if="coverRepositioning">
            <span class="px-2 py-1 text-[11px] bg-void/90 border border-line text-display rounded-sm backdrop-blur-sm">
              上下拖动图片调整位置
            </span>
            <button @click.stop="saveCoverPosition"
                    class="px-3 py-2 md:px-2.5 md:py-1 text-xs bg-accent border border-accent text-onaccent rounded-sm transition-colors">
              完成
            </button>
            <button @click.stop="cancelCoverPosition"
                    class="px-3 py-2 md:px-2.5 md:py-1 text-xs bg-void/90 border border-line text-dim active:text-danger active:border-danger rounded-sm transition-colors backdrop-blur-sm">
              取消
            </button>
          </template>
          <template v-else>
            <button @click.stop="openCoverPicker($event)"
                    class="px-3 py-2 md:px-2.5 md:py-1 text-xs bg-void/90 border border-line text-display active:text-accent active:border-accent rounded-sm transition-colors backdrop-blur-sm">
              更改
            </button>
            <button @click.stop="beginCoverReposition"
                    class="px-3 py-2 md:px-2.5 md:py-1 text-xs bg-void/90 border border-line text-display active:text-accent active:border-accent rounded-sm transition-colors backdrop-blur-sm">
              调整位置
            </button>
            <button @click.stop="removeCover"
                    class="px-3 py-2 md:px-2.5 md:py-1 text-xs bg-void/90 border border-line text-dim active:text-danger active:border-danger rounded-sm transition-colors backdrop-blur-sm">
              移除
            </button>
          </template>
        </div>
        <!-- 仅「调整位置」模式下提示可拖动，日常浏览不干扰 -->
        <div v-if="coverRepositioning" class="absolute bottom-2 left-4 text-[10px] text-display/50 pointer-events-none">
          拖动图片可重新取景
        </div>
      </div>

      <!-- 顶部 padding：有封面时封面已全出血占据状态栏区域，内容按常规 pt-6/md:pt-12；
           无封面时内容列直接顶到屏幕最上（边到边），用 0.5rem + 安全区避开状态栏。
           左右 padding：移动端 pl-2 / pr-4（2026-10-17 再调：块手柄改为**流内**排布后
           不再需要靠大左 padding 把外槽挤回屏幕内，左 8px + 手柄 36px = 文本起点 44px，
           右侧 16px，文本可用宽度 ~352px（412px 屏）；桌面端 md:px-20 不变） -->
      <div class="max-w-4xl w-full mx-auto pb-0 pl-2 pr-4 md:px-20 flex-1 flex flex-col"
           :class="activePage.cover ? 'pt-6 md:pt-12' : 'pt-safe-plus'">
        <!-- 面包屑 + 添加入口（无封面时才显示，避免与封面操作条重复）。
             移动端左侧放汉堡按钮唤出抽屉（桌面端隐藏，侧边栏常驻） -->
        <div class="flex items-start justify-between gap-4 mb-6 md:mb-8">
          <div class="flex items-center gap-1 md:gap-2 text-xs font-['JetBrains_Mono',monospace] text-dim min-w-0">
            <!-- 返回箭头：移动端内容页左上角，点击返回文档列表页（Notion 式页面栈）。
                 仅移动端显示（桌面端侧边栏常驻，无需此按钮）。 -->
            <button class="md:hidden shrink-0 w-11 h-11 flex items-center justify-center rounded-sm text-dim active:text-accent active:bg-panel transition-colors"
                    @click="goToList" title="返回文档列表" aria-label="返回文档列表">
              <svg width="22" height="22" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="15 18 9 12 15 6"></polyline></svg>
            </button>
            <template v-if="activePageBreadcrumbs.length > 0">
             <template v-for="(crumb, idx) in activePageBreadcrumbs" :key="crumb.id">
                <span class="hover:text-display active:text-display cursor-pointer transition-colors truncate max-w-[150px]" @click="activePageId = crumb.id"><span v-if="crumb.icon" class="mr-1">{{ crumb.icon }}</span>{{ crumb.title || '无标题' }}</span>
                <span v-if="idx < activePageBreadcrumbs.length - 1" class="opacity-50">/</span>
             </template>
            </template>
          </div>
          <!-- 一键随机：直接从平台图库取一张没用过的封面，不必先打开设置面板 -->
          <button v-if="!activePage.cover" @click="addRandomCover($event)" :disabled="coverApplying"
                  class="shrink-0 flex items-center gap-1.5 px-3 py-2 md:px-2 md:py-1 text-xs text-dim active:text-accent rounded-sm transition-colors disabled:opacity-50"
                  title="随机添加一张封面">
            <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><rect x="3" y="3" width="18" height="18" rx="2" ry="2"></rect><circle cx="8.5" cy="8.5" r="1.5"></circle><polyline points="21 15 16 10 5 21"></polyline></svg>
            {{ coverApplying ? '正在添加…' : '添加封面' }}
          </button>
          <!-- 移动端内容页全局搜索：侧栏搜索框在「列表页」，进入文档后无法触达。
               复用同一份 searchQuery / searchResults / 最近访问 / 收藏。 -->
          <button class="md:hidden shrink-0 w-11 h-11 flex items-center justify-center rounded-sm text-dim active:text-accent active:bg-panel transition-colors"
                  @click="openSearchSheet" title="全局搜索" aria-label="全局搜索">
            <svg width="19" height="19" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><circle cx="11" cy="11" r="8"></circle><line x1="21" y1="21" x2="16.65" y2="16.65"></line></svg>
          </button>
          <!-- 页面级「···」菜单入口（对齐 Notion：页面操作收敛到内容页右上角） -->
          <button class="shrink-0 w-11 h-11 md:w-8 md:h-8 flex items-center justify-center rounded-sm text-dim active:text-accent hover:text-display hover:bg-panel transition-colors"
                  @click="openPageMenu($event)" title="页面操作" aria-label="页面操作">
            <svg width="18" height="18" viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="2"></circle><circle cx="12" cy="12" r="2"></circle><circle cx="19" cy="12" r="2"></circle></svg>
          </button>
        </div>

        <!-- 文档图标（Notion 的 Page Icon）：位于标题上方的大图标。
             无图标时显示「添加图标」，hover 时高亮；点击唤出选择器 -->
        <div class="mb-2 -ml-1">
          <button ref="titleIconBtnRef"
                  class="w-16 h-16 flex items-center justify-center rounded-md transition-colors group/icon"
                  :class="activePage.icon ? 'text-[64px] leading-none hover:bg-panel/50' : 'text-dim hover:text-accent hover:bg-panel/50'"
                  :title="activePage.icon ? `文档图标：${activePage.icon}（点击修改）` : '添加文档图标'"
                  @click="openIconPicker(activePage.id, $event)">
            <template v-if="activePage.icon">{{ activePage.icon }}</template>
            <svg v-else class="w-10 h-10 opacity-40" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.5">
              <circle cx="12" cy="12" r="10"></circle>
              <path d="M8 14s1.5 2 4 2 4-2 4-2"></path>
              <line x1="9" y1="9" x2="9.01" y2="9"></line>
              <line x1="15" y1="9" x2="15.01" y2="9"></line>
            </svg>
          </button>
        </div>

        <!-- 标题刻意不用 v-model：见下方 onTitleInput 注释（Android IME 组词期间
             受控 value 回写会打断 composing span，把输入的字挤到最末尾）。 -->
        <textarea ref="titleInputRef" rows="1"
               placeholder="无标题"
               @input="onTitleInput"
               @compositionstart="onTitleCompositionStart"
               @compositionend="onTitleCompositionEnd"
               @blur="onTitleBlur"
               @keydown="handleTitleKeyDown"
               class="block w-full bg-transparent border-none outline-none resize-none overflow-hidden whitespace-pre-wrap break-words font-['Rajdhani',sans-serif] text-3xl md:text-5xl font-bold leading-tight tracking-tight text-display placeholder-dim/30 mb-6 md:mb-10 pb-4 border-b border-line"></textarea>

        <div class="flex-1 relative pb-32" @click="onContentClick" @mouseover="onLinkHover" @mouseleave="hideLinkChip"
             @touchstart.passive="onLinkTouchStart" @touchmove.passive="onLinkTouchMove" @touchend="onLinkTouchEnd" @touchcancel="onLinkTouchEnd" @contextmenu="onLinkContextMenu">
          
          <!-- 虚拟滚动：上 spacer（视口上方未渲染块的高度占位） -->
          <div v-if="showSpacers" :style="{ height: vTop + 'px', flexShrink: '0' }" aria-hidden="true"></div>

          <!-- 任务行循环渲染 (含层级缩进与多媒体类型)

               块间距 / 缩进（对齐 Notion web 规则，2026-11-08 调整）：
               - 移动端 / 桌面端统一为 py-px + my-0：同级块间约 6px
                 （相邻块 = 上容器 py-px + 上 ce-block py-0.5 + 下 ce-block py-0.5 + 下容器 py-px
                   ≈ 1+2+2+1 = 6px，对齐 Notion 段落块 6~8px 的极简感）。
               - 垂直间距对齐 Notion：同级一致（≈6px），缩进层级本身不改变块间距；
                 仅在「进入 / 退出一个嵌套组」的边界（当前块与上一块 indentLevel 不同）处
                 额外加 mt-3（12px）组间距，使嵌套内容「成组」、与父级分隔（组边界 ≈18px）。
               - 水平缩进：每层 marginLeft = indentLevel × 1.625rem（≈26px/级，对齐 Notion 的缩进步长）。
               单块内部 .ce-block 的 py-0.5 保持不动。 -->
          <div v-for="(task, index) in displayTasks" :key="task.id" :data-block-id="task.id"
               class="task-item-container group relative flex items-start py-px pr-2 my-0 md:py-px md:my-0 rounded-sm transition-colors duration-150 hover:bg-panel/30"
               :style="{ marginLeft: `${(task.indentLevel || 0) * 1.625}rem` }"
               :class="{ 
                'opacity-50': task.completed && task.type === 'todo',
                'ring-1 ring-danger/70 bg-danger/10': highlightTaskId === task.id,
                'opacity-30 scale-[0.98] border border-dashed border-dim/50': draggedTaskId === task.id,
                'shadow-[inset_0_2px_0_0_var(--cyan-glow)] bg-panel/30': dragOverTaskId === task.id && dropPosition === 'top',
                'shadow-[inset_0_-2px_0_0_var(--cyan-glow)] bg-panel/30': dragOverTaskId === task.id && dropPosition === 'bottom',
                'ring-1 ring-accent/70 bg-accent/5': selectedTaskIds.has(task.id),
                'bg-surface/70 rounded-md': task.type === 'callout',
                // 对齐 Notion：同级块间距一致；仅在缩进层级变化（进入/退出嵌套组）边界加 8px 组间距，
                // 使嵌套内容「成组」、与父级分隔（组边界 ≈14px，组内仍为 ≈6px）。
                'mt-3': index > 0 && (displayTasks[index - 1]?.indentLevel || 0) !== (task.indentLevel || 0),
              }"
               :draggable="draggableTaskId === task.id"
               @dragstart="handleDragStart($event, task)"
               @dragover.prevent="handleDragOver($event, task)"
               @dragleave="handleDragLeave($event, task)"
               @drop.prevent="handleDrop($event, task)"
               @dragend="handleDragEnd">

            <!-- 缩进引导线已移除：默认态几乎不可见（bg-panel），层级感由 marginLeft 缩进本身承担，
                 留着只会让多层嵌套的页面看起来布满竖线（对齐 Notion：无引导线）。 -->

            <!-- 垂直对齐容器：手柄与块类型标记各自套用本容器，使其与右侧文字首行的水平中线严格对齐。

                 为什么不用硬编码 top：文字行高随块类型变化（text→24px，h2→32.5px，h1→39px），
                 任何固定 top 都对不上，表现为控件整体偏高。

                 对齐原理（依赖两个值，改动时需同步）：
                 - items-start 让内部内容从顶部开始；
                 - mt-[2px] 抵消 .ce-block 的 py-0.5，使内容盒顶边与文字行盒顶边齐平；
                 - h-[1lh] 把内容盒高度限制为「首行行高」，再 items-center 即精确落在行内中线。
                   lh 单位取元素自身的 line-height，故这里必须复用文字的 leading-[1.5]
                   与字号（getFontSizeClass），否则算出的行高与文字不一致。

                 鲁棒性：多行文本或图片等超高块同样正确（容器被拉高，但内容仍锚定首行）；
                 旧浏览器不支持 lh 单位时 height 退化为 auto，误差 < 0.5px，可接受。

                 水平布局见下方「手柄槽 + 标记列」两列：手柄桌面走临界外槽（不占流宽），
                 标记列 in-flow 贴正文左缘、列表文字右缩进一列，与 Notion 一致。 -->
            <!-- 左区对齐 Notion（手机 / 桌面分治）：
                 ① 手柄槽（+ / 6 点拖拽）：仅 md+ 渲染，绝对定位到正文左侧留白
                    （md:-translate-x-[84px]），不占流宽。
                    手机端整体 hidden：Notion Android 行前没有 6 个点，且聚焦时冒出手柄
                    既突兀又会占掉 36px 正文宽度。移除后正文左缘与标题严格对齐。
                 ② 标记列（复选框 / 折叠三角 / 圆点 / 序号 / 标注图标）：in-flow，宽一列(24px)，
                    列表文字随之右缩进一列，与 Notion 一致。 -->
            <div class="hidden md:flex md:absolute md:left-0 md:top-0 md:-translate-x-[84px] md:w-[84px] md:items-start md:justify-end md:pr-1 md:pointer-events-none">
              <div class="flex items-center gap-1 mt-[2px] h-[1lh] leading-[1.5] md:pointer-events-auto" :class="getFontSizeClass(task)">
                <!-- 悬浮控制手柄：桌面端只跟随鼠标所在行；触屏无 hover，退化为聚焦该块时显示。
                     可见性完全由 CSS 媒体查询决定，刻意不用「hover 或聚焦」二选一 -->
                <div class="row-handles flex items-center gap-1 transition-opacity z-30"
                     :class="{ 'is-active': focusedTaskId === task.id }"
                     draggable="false">
                  <!-- 「+」插入按钮在移动端隐藏：外槽放不下，插入块用回车即可（Notion 移动端同样没有该按钮） -->
                  <span class="hidden md:inline-flex items-center justify-center w-9 h-9 md:w-7 md:h-7 cursor-pointer text-dim active:text-accent active:bg-panel rounded transition-colors"
                        draggable="false"
                        @mousedown.stop.prevent="onInsertMouseDown(task.id, $event)"
                        @touchstart.stop.prevent="insertTask(task.id, 'below')"
                        title="点击在下方插入（Alt+点击在上方插入）">
                    <svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round" stroke-linejoin="round" style="pointer-events: none;">
                      <line x1="12" y1="5" x2="12" y2="19"></line>
                      <line x1="5" y1="12" x2="19" y2="12"></line>
                    </svg>
                  </span>
                  <!-- 桌面：拖拽排序手柄 + 点击操作菜单；触屏：仅作操作菜单入口（拖拽排序为桌面专属，
                       触屏下显式降级，避免制造无法触达的桌面交互，与 Notion 移动端一致） -->
                  <div :class="isCoarsePointer ? 'cursor-pointer' : 'cursor-grab active:cursor-grabbing'"
                       class="text-dim active:text-display p-2.5 md:p-1 select-none"
                       @mousedown="!isCoarsePointer && (draggableTaskId = task.id)"
                       @mouseup="draggableTaskId = null"
                       @mouseleave="draggableTaskId = null"
                       @click="isCoarsePointer ? undefined : openActionMenu($event, task.id)"
                       @touchstart.stop="onHandleTouchStart(task, $event)"
                       :title="isCoarsePointer ? '长按拖拽 / 轻点操作菜单' : '拖拽排序 / 点击操作菜单'">
                    <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round">
                      <circle cx="9" cy="12" r="1"></circle><circle cx="9" cy="5" r="1"></circle><circle cx="9" cy="19" r="1"></circle>
                      <circle cx="15" cy="12" r="1"></circle><circle cx="15" cy="5" r="1"></circle><circle cx="15" cy="19" r="1"></circle>
                    </svg>
                  </div>
                </div>
              </div>
            </div>

            <!-- 标记列（in-flow）：标记左缘贴合正文左缘（=标题左缘），列表文字随之右缩进一列（w-6=24px），对齐 Notion。 -->
            <div v-if="hasBlockMarker(task)" class="shrink-0 w-6 flex items-start justify-start">
              <div class="flex items-center mt-[2px] h-[1lh] leading-[1.5]" :class="getFontSizeClass(task)">
                <div v-if="task.type === 'bullet'" class="w-5 shrink-0 flex items-center justify-center">
                  <div class="w-1.5 h-1.5 rounded-full bg-accent/80 shadow-[0_0_10px_rgba(0,240,255,0.4)]"></div>
                </div>
                <div v-else-if="task.type === 'numbered'" class="w-5 shrink-0 flex items-center justify-end">
                  <span class="font-['JetBrains_Mono',monospace] text-[13px] text-accent/80 select-none">{{ getNumberedIndex(task) }}.</span>
                </div>
                <div v-else-if="task.type === 'todo'" class="w-5 shrink-0 flex items-center justify-center">
                  <div class="relative w-[1em] h-[1em] flex items-center justify-center">
                    <input type="checkbox" :checked="task.completed" @change="(e) => updateTask(task.id, { completed: (e.target as HTMLInputElement).checked })"
                           class="peer appearance-none w-[1em] h-[1em] border-[1.5px] border-line bg-void checked:border-accent checked:bg-accent/20 cursor-pointer transition-all rounded-none outline-none"
                           style="clip-path: polygon(2px 0, 100% 0, 100% calc(100% - 2px), calc(100% - 2px) 100%, 0 100%, 0 2px)" />
                    <svg class="absolute w-[0.7em] h-[0.7em] text-accent pointer-events-none transition-opacity" :class="task.completed ? 'opacity-100' : 'opacity-0'" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="3">
                      <path stroke-linecap="square" stroke-linejoin="miter" d="M5 13l4 4L19 7" />
                    </svg>
                  </div>
                </div>
                <button v-else-if="isCollapsible(task)"
                        @click="toggleCollapse(task)"
                        class="relative w-5 h-5 shrink-0 flex items-center justify-center text-dim active:text-accent active:bg-panel rounded transition-colors before:absolute before:-inset-2 before:content-['']"
                        :title="task.payload?.collapsed ? '展开' : '折叠'">
                  <svg class="w-3.5 h-3.5 transition-transform duration-150" :class="{ 'rotate-90': !task.payload?.collapsed }" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="3"><polyline points="9 18 15 12 9 6"></polyline></svg>
                </button>
                <div v-else-if="task.type === 'callout'" class="w-5 shrink-0 flex items-start justify-center select-none text-[15px] leading-5">
                  {{ task.payload?.icon || '💡' }}
                </div>
              </div>
            </div>

            <!-- 引用竖线：装饰元素，贴在文字左侧（quote 的 flex-1 有 pl-4 让出空间） -->
            <div v-if="task.type === 'quote'" class="absolute -left-4 top-2 bottom-2 w-0.5 bg-warn rounded-full shadow-[0_0_8px_rgba(255,176,0,0.4)]"></div>

            <template v-if="EDITABLE_TYPES.includes(task.type)">
              <div class="flex-1 relative">
                <!-- P2 Phase B 切流：块正文 = CRDT，绑定到本块专属 Y.XmlFragment；
                     关闭开关或通道就绪前，仍是下方裸 contenteditable，零影响。 -->
                <YjsBlockContent
                  v-if="yjsCutoverOn && cutoverReady"
                  :ref="(c) => setBlockEditor(task.id, c)"
                  :handle="(yjsCutoverOn && cutoverReady ? getCutoverHandle() : null) as any"
                  :block-id="task.id"
                  :initial-html="task.content"
                  :placeholder="getPlaceholder(task.type)"
                  class="ce-block w-full leading-[1.5] py-0.5 font-sans min-h-[24px] cursor-text"
                  :class="getTextClass(task)"
                  @update="(html) => updateTask(task.id, { content: html })"
                  @navigate="(id) => selectPage(id)" />
                <!-- 默认路径：裸 ContentEditable 富文本 -->
                <div v-else
                     :ref="(el) => setInputRef(el, task)"
                     contenteditable="true" 
                     @input="(e) => handleInput(e, task)"
                     @keydown="(e) => handleKeyDown(e, task, index)"
                     @paste="(e) => handlePaste(e, task, index)"
                     @compositionstart="onCompositionStart"
                     @compositionend="(e) => onCompositionEnd(e, task)"
                     @focus="onBlockFocus(task.id)"
                     @blur="onBlockBlur"
                     :data-task-id="task.id"
                     :data-placeholder="getPlaceholder(task.type)"
                     class="ce-block w-full bg-transparent border-none outline-none leading-[1.5] py-0.5 font-sans min-h-[24px] cursor-text"
                     :class="[getTextClass(task), { 'show-placeholder': focusedTaskId === task.id }]">
                </div>
              </div>
            </template>

            <!-- 提及菜单：[[ 唤出页面链接（对齐 Notion 的双向链接入口） -->
            <div v-if="mentionTaskId === task.id"
                 class="absolute left-0 w-64 bg-void border border-line shadow-2xl rounded-sm z-50 flex flex-col overflow-hidden"
                 :class="slashMenuPosition === 'top' ? 'bottom-full mb-2' : 'top-full mt-2'">
              <div class="px-3 py-2 text-xs text-dim uppercase tracking-wider font-['Rajdhani',sans-serif] bg-void z-10 border-b border-line/50 shadow-sm shrink-0">
                {{ filteredMentionPages.length > 0 ? '链接到页面' : '无匹配页面' }}
              </div>
              <div class="overflow-y-auto max-h-[220px] py-1 custom-scrollbar">
                <div v-for="(page, idx) in filteredMentionPages" :key="page.id"
                     @mousedown.prevent="insertPageLink(task.id, page.id)"
                     class="flex items-center gap-2 px-3 py-2 cursor-pointer transition-colors"
                     :class="idx === mentionIndex ? 'bg-panel/80' : 'hover:bg-panel/40'">
                  <span v-if="page.icon" class="text-[15px] leading-none shrink-0">{{ page.icon }}</span>
                  <svg v-else class="w-4 h-4 shrink-0 opacity-70" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline></svg>
                  <span class="text-sm truncate" :class="idx === mentionIndex ? 'text-accent' : 'text-display'">{{ page.title || '无标题' }}</span>
                </div>
                <div v-if="filteredMentionPages.length === 0"
                     @mousedown.prevent="insertPageLink(task.id, null)"
                     class="flex items-center gap-2 px-3 py-2 cursor-pointer hover:bg-panel/40">
                  <span class="text-sm text-dim">+ 新建页面「{{ mentionQuery }}」并链接</span>
                </div>
              </div>
            </div>

            <!-- 多媒体区块：图片上传器 (Image Block) -->
            <div v-else-if="task.type === 'image'" class="flex-1 mt-1 relative group/img"
                 tabindex="0"
                 @mousedown="selectedMediaId = task.id"
                 @touchstart.stop="selectedMediaId = task.id"
                 @dblclick="task.payload?.url && openImagePreview(task.payload.url)"
                 @keydown.enter.prevent="insertTask(task.id, 'below')"
                 @keydown.backspace.prevent="deleteBlockAndFocus(task)"
                 @keydown.delete.prevent="deleteBlockAndFocus(task)">
              <!-- 适应内容宽度（Notion 默认）：宽度取 min(原图宽, 内容列宽)。
                   小图按原始尺寸显示，不强行拉伸；超宽的图缩进列宽内。
                   注意不要加 max-h 之类的硬高度上限——竖版大图（如 3072×4096 的扫板书页）
                   会被压到几百像素高，正是「导入后看不清」的来源之一。 -->
              <img v-if="task.payload?.url" :src="resolveAssetUrl(task.payload?.url)"
                   :style="imageStyle(task.payload?.url)"
                   @load="onImgLoad(task.payload?.url, $event)"
                   class="max-w-full rounded-md border border-line shadow-sm object-contain block" />
              <!-- 图片操作浮层：放大 / 替换 / 删除。
                   desktop 靠 hover，触屏无 hover 故点击后（selectedMediaId）常驻显示 -->
              <div v-if="task.payload?.url"
                   class="absolute top-2 right-2 flex items-center gap-1 transition-opacity z-10"
                   :class="selectedMediaId === task.id ? 'opacity-100' : 'opacity-0 group-hover/img:opacity-100'">
                <!-- 放大查看：双击也能开，但双击不可发现，给一个显式入口（对齐 Notion 的全屏按钮） -->
                <button @mousedown.stop.prevent="openImagePreview(task.payload.url)"
                        @touchstart.stop.prevent="openImagePreview(task.payload.url)"
                        title="放大查看"
                        class="w-9 h-9 md:w-7 md:h-7 flex items-center justify-center bg-void/90 border border-line text-dim hover:text-accent hover:border-accent rounded-sm transition-colors backdrop-blur-sm">
                  <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><polyline points="15 3 21 3 21 9"></polyline><polyline points="9 21 3 21 3 15"></polyline><line x1="21" y1="3" x2="14" y2="10"></line><line x1="3" y1="21" x2="10" y2="14"></line></svg>
                </button>
                <button @mousedown.stop.prevent="triggerImageUpload(task.id)"
                        @touchstart.stop.prevent="triggerImageUpload(task.id)"
                        title="替换图片"
                        class="w-9 h-9 md:w-7 md:h-7 flex items-center justify-center bg-void/90 border border-line text-dim hover:text-accent hover:border-accent rounded-sm transition-colors backdrop-blur-sm">
                  <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round"><path d="M21 12a9 9 0 0 1-9 9c-9 9-9 0 0-9 9-9 9 0 0-9z"></path><path d="M21 3v6h-6"></path><path d="M3 21v-6h6"></path></svg>
                </button>
                <button @mousedown.stop.prevent="deleteBlockAndFocus(task)"
                        @touchstart.stop.prevent="deleteBlockAndFocus(task)"
                        title="删除图片"
                        class="w-9 h-9 md:w-7 md:h-7 flex items-center justify-center bg-void/90 border border-line text-dim hover:text-danger hover:border-danger rounded-sm transition-colors backdrop-blur-sm">
                  <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
                </button>
              </div>
              <div v-else class="w-full h-32 border-2 border-dashed border-line bg-surface hover:bg-panel/50 flex flex-col items-center justify-center rounded-md cursor-pointer hover:border-accent transition-all" @click="triggerImageUpload(task.id)">
                  <svg class="w-8 h-8 text-dim mb-2" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><path stroke-linecap="round" stroke-linejoin="round" d="M4 16l4.586-4.586a2 2 0 012.828 0L16 16m-2-2l1.586-1.586a2 2 0 012.828 0L20 14m-6-6h.01M6 20h12a2 2 0 002-2V6a2 2 0 00-2-2H6a2 2 0 00-2 2v12a2 2 0 002 2z"></path></svg>
                  <span class="text-sm font-['JetBrains_Mono',monospace] text-dim">点击选择图片，或拖拽文件至屏幕任意位置</span>
              </div>
              <!-- 上传输入框常驻：既服务初始上传，也服务「替换图片」 -->
              <input type="file" :id="'img-upload-'+task.id" class="hidden" @change="(e) => handleImageUpload(e, task.id)" accept="image/*">
            </div>

            <!-- 多行代码容器 (Code Block) -->
            <div v-else-if="task.type === 'codeblock'" class="flex-1 mt-1 bg-void border border-line rounded-md overflow-hidden font-['JetBrains_Mono',monospace] shadow-inner relative group/code">
              <div class="flex items-center justify-between px-4 py-2 bg-surface border-b border-line">
                  <div class="flex items-center gap-2">
                    <span class="w-2.5 h-2.5 rounded-full bg-danger/80"></span>
                    <span class="w-2.5 h-2.5 rounded-full bg-warn/80"></span>
                    <span class="w-2.5 h-2.5 rounded-full bg-accent/80"></span>
                  </div>
                  <select v-model="task.payload.language" class="bg-transparent text-xs font-bold text-dim hover:text-accent outline-none cursor-pointer uppercase tracking-wider">
                    <option value="javascript">JavaScript</option>
                    <option value="python">Python</option>
                    <option value="vue">Vue / HTML</option>
                    <option value="rust">Rust</option>
                  </select>
              </div>
              <textarea v-model="task.payload.code" @keydown.tab.prevent="insertTabInCode($event, task)" class="w-full bg-transparent text-accent p-4 text-sm outline-none resize-y min-h-[120px] custom-scrollbar leading-[1.5]" placeholder="// TYPE YOUR DIRECTIVES HERE..."></textarea>
            </div>

            <!-- 可视化看板 (Kanban / Database)。
                 移动端单栏折叠：<640px 时取消横向滚动与 min-w-max，改为纵向堆叠，
                 每列从固定 256px 宽变为整宽（与 Notion 移动端「分栏折叠为单栏」一致）。
                 桌面端维持横排三列 + 横向滚动。 -->
            <div v-else-if="task.type === 'kanban'" class="flex-1 mt-1 overflow-x-auto custom-scrollbar pb-4 pt-2 md:overflow-x-auto">
               <div class="flex flex-col gap-4 px-1 md:flex-row md:gap-4 md:min-w-max md:px-1">
                   <div v-for="col in task.payload.columns" :key="col.id" class="w-full md:w-64 bg-surface border border-line rounded-md flex flex-col p-3 shrink-0 shadow-lg">
                       <div class="flex items-center justify-between mb-3 px-1">
                          <div class="text-sm font-bold font-['Rajdhani',sans-serif] text-display tracking-wide">{{col.title}}</div>
                          <div class="text-xs bg-panel text-dim px-2 rounded-full">{{ col.cards.length }}</div>
                       </div>
                       <div class="flex flex-col gap-2 flex-1">
                           <div v-for="(card, cIdx) in col.cards" :key="card.id" class="bg-panel border border-line/50 p-2.5 rounded-sm text-sm text-display shadow-sm relative group/card">
                               {{card.text}}
                               <button @click="deleteKanbanCard(task, col, Number(cIdx))" class="absolute top-1 right-1 p-1 opacity-0 group-hover/card:opacity-100 text-dim hover:text-danger transition-all"><svg width="12" height="12" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg></button>
                           </div>
                           <input type="text" placeholder="+ 新建数据片" class="bg-transparent border border-dashed border-line hover:border-accent/50 focus:border-accent focus:bg-panel/30 rounded-sm px-3 py-1.5 text-sm outline-none text-display transition-all mt-1 font-['JetBrains_Mono',monospace]" @keydown.enter="(e) => addKanbanCard(e, task, col)">
                       </div>
                   </div>
               </div>
            </div>

            <!-- 分割线 (Divider) -->
            <div v-else-if="task.type === 'divider'" class="flex-1 py-3">
              <div class="w-full h-px bg-panel"></div>
            </div>

            <!-- 统一 Slash 命令弹出菜单 -->
            <div v-if="activeSlashTaskId === task.id" 
                 class="absolute left-0 w-64 bg-void border border-line shadow-2xl rounded-sm z-50 flex flex-col overflow-hidden"
                 :class="slashMenuPosition === 'top' ? 'bottom-full mb-2' : 'top-full mt-2'">
              <div class="px-3 py-2 text-xs text-dim uppercase tracking-wider font-['Rajdhani',sans-serif] bg-void z-10 border-b border-line/50 shadow-sm shrink-0">{{ filteredSlashOptions.length > 0 ? '基础区块 & 多媒体容器' : '无匹配命令' }}</div>
              <div class="overflow-y-auto max-h-[260px] py-1 custom-scrollbar">
                <div v-for="(option, idx) in filteredSlashOptions" :key="option.id"
                     :ref="(el) => setSlashItemRef(el, idx)"
                     @mousedown.prevent="executeSlashCommand(task.id, option.id)"
                     class="flex items-center gap-3 px-3 py-2 cursor-pointer transition-colors"
                     :class="idx === slashIndex ? 'bg-panel/80' : 'hover:bg-panel/40'">
                  <div class="w-8 h-8 flex items-center justify-center shrink-0 rounded-sm font-['JetBrains_Mono',monospace] text-sm border"
                       :class="idx === slashIndex ? 'border-accent text-accent bg-accent/10 shadow-[0_0_8px_rgba(0,240,255,0.3)]' : 'border-line text-dim bg-surface'">
                    {{ option.icon }}
                  </div>
                  <div class="flex flex-col min-w-0">
                    <span class="text-sm font-medium truncate" :class="idx === slashIndex ? 'text-accent' : 'text-display'">{{ option.label }}</span>
                    <span class="text-[11px] text-dim truncate">{{ option.desc }}</span>
                  </div>
                </div>
              </div>
            </div>

          </div>

          <!-- 虚拟滚动：下 spacer（视口下方未渲染块的高度占位） -->
          <div v-if="showSpacers" :style="{ height: vBottom + 'px', flexShrink: '0' }" aria-hidden="true"></div>

          <!-- 反向链接（Backlinks）：自动聚合引用本页的页面 -->
          <div v-if="backlinks.length > 0" class="mt-12 pt-4 border-t border-line">
            <div class="text-[11px] font-['JetBrains_Mono',monospace] text-dim uppercase tracking-wider font-bold mb-2">
              反向链接 · {{ backlinks.length }}
            </div>
            <div class="space-y-1">
              <div v-for="bl in backlinks" :key="bl.page.id"
                   class="flex items-start gap-2 text-sm text-dim hover:text-accent cursor-pointer transition-colors px-2 py-1 rounded-sm hover:bg-panel/40"
                   @click="activePageId = bl.page.id">
                <span v-if="bl.page.icon" class="text-[15px] leading-none mt-0.5 shrink-0">{{ bl.page.icon }}</span>
                <svg v-else class="w-4 h-4 mt-0.5 shrink-0 opacity-70" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline></svg>
                <div class="min-w-0">
                  <div class="truncate">{{ bl.page.title || '无标题' }}</div>
                  <div class="text-xs text-dim/70 truncate">{{ bl.excerpt }}</div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </main>
    </Transition>

    <!-- 图片全屏预览（工具栏「放大查看」或双击打开；点遮罩 / 关闭按钮 / Esc 退出） -->
    <div v-if="previewImageUrl" class="fixed inset-0 z-[60] bg-black/90 flex items-center justify-center p-4 md:p-8"
         @click="closeImagePreview()" @touchstart.stop="closeImagePreview()">
      <img :src="resolveAssetUrl(previewImageUrl)" class="max-w-full max-h-full object-contain rounded-sm" @click.stop @touchstart.stop />
      <button @click.stop="closeImagePreview()" @touchstart.stop.prevent="closeImagePreview()"
              class="absolute top-3 right-3 w-11 h-11 md:w-9 md:h-9 flex items-center justify-center bg-void/90 border border-line text-dim hover:text-danger hover:border-danger rounded-sm transition-colors backdrop-blur-sm" title="关闭 (Esc)">
        <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
      </button>
    </div>

    <!-- 设置面板：入口在侧边栏右上角齿轮（原生底部 Tab 已移除） -->
    <SettingsPanel :visible="settingsOpen" :dirty-title-count="notionIdTitleCount" :title-echo-count="titleEchoBlockCount" :dead-link-count="deadLinkCount" :duplicate-block-count="duplicateBlockCount" :duplicate-doc-count="duplicateDocCount" :divergent-doc-count="divergentDocCount" :wrongly-killed-count="wronglyKilledCount" @close="settingsOpen = false" @export-md="exportMarkdown" @export-all-zip="exportAllMarkdownZip" @open-notion-import="openNotionImportWizard" @clean-titles="cleanNotionIdTitles" @clean-title-echo="cleanTitleEchoBlocks" @clean-links="cleanDeadLinks" @clean-dup-blocks="dedupBlocks" @clean-dup-pages="dedupPages" @restore-killed-blocks="restoreWronglyKilledBlocks" />

    <!-- 轻提示（导出等异步操作的反馈） -->
    <transition name="fade">
      <div v-if="exportToast" class="fixed bottom-4 left-1/2 -translate-x-1/2 z-[300] px-4 py-2 rounded-sm bg-void/95 border border-line text-xs font-['JetBrains_Mono',monospace] text-accent shadow-2xl">
        {{ exportToast }}
      </div>
    </transition>

    <!-- 悬浮防遮挡菜单 & 全局操作菜单 (与之前一致，保持精简引用) -->
    <!-- ... -->
    <!-- 选中文本后的浮动格式工具栏（对齐 Notion 的 selection toolbar） -->
    <!-- 触屏常驻工具条：块操作面板打开时先让位，关闭后自动恢复（visible 状态保留） -->
    <div v-if="formatToolbar.visible && toolbarActive && !actionMenuConfig.isOpen && !anyMobileSheetOpen"
         class="format-toolbar fixed z-50 flex items-center gap-0.5 px-1 py-1 bg-void border border-line shadow-2xl rounded-sm"
         :class="isCoarsePointer ? 'format-toolbar--touch' : ''"
         :style="formatToolbarStyle">
      <!-- Notion 键盘条最左固定「+」：打开「插入 / 转换」合并面板。手机端没有行前 + 按钮，
           也不该强迫用户切到符号键盘打 /。桌面端行前已有外槽 +，这里不重复。 -->
      <button v-if="isCoarsePointer" @pointerdown.prevent="openInsertSheet()" title="插入 / 转换" aria-label="插入或转换区块" class="ft-btn font-bold text-lg text-accent">+</button>
      <div v-if="isCoarsePointer" class="w-px h-4 bg-panel mx-0.5"></div>
      <!-- 开关态由 queryCommandState 显式计算，按压态由 JS 定时器清除：
           触屏 :hover/:active 会粘滞且 pointerdown.prevent 抑制合成 mouseup，
           不能再让浏览器伪类决定「按钮有没有被按下」。 -->
      <button @pointerdown.prevent="onFormatPress('bold')" :class="{ 'ft-btn--on': activeFormats.bold, 'ft-btn--pressed': pressedFormat === 'bold' }" title="加粗 (Ctrl/Cmd+B)" class="ft-btn font-bold">B</button>
      <button @pointerdown.prevent="onFormatPress('italic')" :class="{ 'ft-btn--on': activeFormats.italic, 'ft-btn--pressed': pressedFormat === 'italic' }" title="斜体 (Ctrl/Cmd+I)" class="ft-btn italic">I</button>
      <button @pointerdown.prevent="onFormatPress('underline')" :class="{ 'ft-btn--on': activeFormats.underline, 'ft-btn--pressed': pressedFormat === 'underline' }" title="下划线 (Ctrl/Cmd+U)" class="ft-btn underline">U</button>
      <button @pointerdown.prevent="onFormatPress('strikeThrough')" :class="{ 'ft-btn--on': activeFormats.strikeThrough, 'ft-btn--pressed': pressedFormat === 'strikeThrough' }" title="删除线 (Ctrl/Cmd+Shift+S)" class="ft-btn line-through">S</button>
      <!-- 触屏只保留高频格式键（+ / B I U S / T⇄ / ⋯ / 收键盘 = 8 个 44px 按钮），
           低频的行内代码 / 链接 / 文字颜色 / 高亮收进「+」面板的「更多格式」，
           否则 12 个按钮会把 412px 宽的键盘条撑出屏幕。桌面端保持全量不变。 -->
      <template v-if="!isCoarsePointer">
        <div class="w-px h-4 bg-panel mx-0.5"></div>
        <button @pointerdown.prevent="execFormat('code')" title="行内代码 (Ctrl/Cmd+E)" class="ft-btn font-['JetBrains_Mono',monospace] text-xs">&lt;/&gt;</button>
        <button @pointerdown.prevent="execFormat('link')" title="链接 (Ctrl/Cmd+K)" class="ft-btn">
          <svg width="13" height="13" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"></path><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"></path></svg>
        </button>
        <div class="w-px h-4 bg-panel mx-0.5"></div>
        <button @pointerdown.prevent="colorPanel = colorPanel === 'text' ? null : 'text'" title="文本颜色" class="ft-btn font-bold">A</button>
        <button @pointerdown.prevent="colorPanel = colorPanel === 'bg' ? null : 'bg'" title="背景高亮" class="ft-btn relative">
          <span class="px-1 bg-warn/30 text-warn rounded-sm">H</span>
        </button>
      </template>
      <!-- 手机端移除行前 6 点手柄后，变类型 / 块操作入口收敛到键盘上方工具条。
           T⇄ 打开「转换区块为」完整面板；⋯ 打开 Notion 式自有块菜单（复制/移动/转换/删除）。 -->
      <template v-if="isCoarsePointer">
        <div class="w-px h-4 bg-panel mx-0.5"></div>
        <button @pointerdown.prevent="openActionMenuForCurrentBlock()" title="变类型 / 转换区块" class="ft-btn font-bold text-xs">T⇄</button>
        <button @pointerdown.prevent="openBlockMenu(resolveToolbarBlockId())" title="块操作（复制 / 移动 / 删除）" class="ft-btn font-bold">⋯</button>
        <button @pointerdown.prevent="runToolbarCommand('dismiss')" title="收起键盘" aria-label="收起键盘" class="ft-btn text-xs">⌨</button>
      </template>
      <!-- 颜色面板：触屏时工具条吸底，面板必须向上展开，否则画到键盘底下 -->
      <div v-if="colorPanel && !isCoarsePointer"
           class="absolute left-0 flex gap-1 px-2 py-1.5 bg-void border border-line shadow-2xl rounded-sm top-full mt-1">
        <button v-for="c in colorPalette" :key="c.value"
                @pointerdown.prevent="applyColor(c.value)"
                class="color-swatch w-5 h-5 rounded-sm border border-line hover:scale-110 transition-transform"
                :style="{ background: c.value }" :title="c.label"></button>
        <button @pointerdown.prevent="applyColor('transparent')" class="color-swatch w-5 h-5 rounded-sm border border-dim text-[10px] text-dim flex items-center justify-center" title="清除">/</button>
      </div>
    </div>

    <!-- 链接输入弹窗（替代原生 prompt：原生弹窗会抢焦点导致选区丢失，且观感突兀） -->
    <div v-if="linkDialog.visible" class="nexus-link-dialog fixed inset-0 z-[60] flex items-center justify-center bg-black/60 backdrop-blur-sm p-3"
         :style="fullOverlayStyle" @touchstart.passive.self="armBackdrop($event)" @mousedown.self="armBackdrop($event)" @click.self="closeFromBackdrop(closeLinkDialog)">
      <div class="w-full max-w-[420px] max-h-full overflow-y-auto bg-void border border-line shadow-2xl rounded-md">
        <div class="px-4 py-3 border-b border-line/60 flex items-center gap-2">
          <svg class="w-4 h-4 text-accent" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M10 13a5 5 0 0 0 7.54.54l3-3a5 5 0 0 0-7.07-7.07l-1.72 1.71"></path><path d="M14 11a5 5 0 0 0-7.54-.54l-3 3a5 5 0 0 0 7.07 7.07l1.71-1.71"></path></svg>
          <span class="text-sm font-bold tracking-wide text-display">{{ linkDialog.editEl ? '编辑链接' : '添加链接' }}</span>
        </div>
        <div class="p-4 space-y-3">
          <div>
            <label class="block text-xs text-dim mb-1.5 uppercase tracking-wider">地址</label>
            <input ref="linkInputRef" v-model="linkDialog.url" type="text"
                   placeholder="https://"
                   @keydown.enter.prevent="confirmLink"
                   @keydown.esc.prevent="closeLinkDialog"
                   class="w-full bg-void border border-line focus:border-accent outline-none px-3 py-2 text-sm text-display rounded-sm transition-colors" />
          </div>
          <div v-if="linkDialog.selectedText && !linkDialog.editEl" class="text-xs text-dim truncate">
            将链接应用到：<span class="text-accent">{{ linkDialog.selectedText }}</span>
          </div>
        </div>
        <div class="px-4 py-3 border-t border-line/60 flex justify-end gap-2">
          <button @click="closeLinkDialog" class="px-3 py-1.5 text-sm text-dim hover:text-display transition-colors">取消</button>
          <button @click="confirmLink" class="px-4 py-1.5 text-sm font-bold text-onaccent bg-accent hover:bg-accent2 rounded-sm transition-colors">确认</button>
        </div>
      </div>
    </div>

    <!-- 链接预览卡（Notion 式）：桌面端 hover 浮出小气泡；触屏无 hover，长按弹出底部菜单。
         两者复用同一份 linkChip 状态，内容均为「预览 + 打开/复制/编辑/移除」。 -->
    <!-- 桌面气泡 -->
    <div v-if="linkChip.visible && !isCoarsePointer"
         class="fixed z-[60] flex flex-col gap-1.5 px-2.5 py-2 rounded-md bg-panel border border-line shadow-xl max-w-[86vw]"
         :style="{ left: `${linkChip.x}px`, top: `${linkChip.y}px` }"
         @mouseenter="keepLinkChip" @mouseleave="hideLinkChip">
      <div class="flex items-center gap-1.5 min-w-0">
        <img v-if="linkChip.favicon" :src="linkChip.favicon" @error="linkChip.favicon = ''" class="w-3.5 h-3.5 rounded-sm shrink-0" alt="" />
        <span class="text-xs font-semibold text-display truncate">{{ linkChip.previewTitle || (linkChip.pageId ? '页内链接' : linkChip.href) }}</span>
      </div>
      <div v-if="linkChip.previewSnippet" class="text-[11px] text-dim truncate max-w-[260px]">{{ linkChip.previewSnippet }}</div>
      <div v-if="linkChip.copied" class="text-[11px] text-accent font-['JetBrains_Mono',monospace]">已复制 ✓</div>
      <template v-else>
        <div class="flex items-center gap-1 flex-wrap">
          <button class="shrink-0 text-[11px] font-['JetBrains_Mono',monospace] text-accent hover:underline" @click.stop="openLinkChip">打开 ↗</button>
          <button class="shrink-0 text-[11px] font-['JetBrains_Mono',monospace] text-dim hover:text-display" @click.stop="copyLinkChip">复制</button>
          <button class="shrink-0 text-[11px] font-['JetBrains_Mono',monospace] text-dim hover:text-display" @click.stop="editLinkChip">编辑</button>
          <button class="shrink-0 text-[11px] font-['JetBrains_Mono',monospace] text-dim hover:text-danger" @click.stop="unlinkChip">移除</button>
        </div>
      </template>
    </div>
    <!-- 移动端底部菜单 -->
    <div v-if="linkChip.visible && isCoarsePointer"
         class="fixed inset-0 z-[60] flex items-end justify-center bg-black/50" @click.self="hideLinkChip">
      <div class="w-full max-w-[480px] bg-void border-t border-line rounded-t-xl pb-[env(safe-area-inset-bottom,0px)]">
        <div class="w-10 h-1 rounded-full bg-dim/60 mx-auto my-2"></div>
        <div class="px-4 py-2 border-b border-line/60">
          <div class="flex items-center gap-2 min-w-0">
            <img v-if="linkChip.favicon" :src="linkChip.favicon" @error="linkChip.favicon = ''" class="w-4 h-4 rounded-sm shrink-0" alt="" />
            <span class="text-sm font-semibold text-display truncate">{{ linkChip.previewTitle || (linkChip.pageId ? '页内链接' : linkChip.href) }}</span>
          </div>
          <div v-if="linkChip.previewSnippet" class="text-xs text-dim truncate mt-0.5">{{ linkChip.previewSnippet }}</div>
        </div>
        <div v-if="linkChip.copied" class="px-4 py-3 text-sm text-accent">已复制 ✓</div>
        <template v-else>
          <button class="w-full text-left px-4 py-3 text-sm text-display hover:bg-panel/40 transition-colors" @click.stop="openLinkChip">打开 ↗</button>
          <button class="w-full text-left px-4 py-3 text-sm text-display hover:bg-panel/40 transition-colors" @click.stop="copyLinkChip">复制链接</button>
          <button class="w-full text-left px-4 py-3 text-sm text-display hover:bg-panel/40 transition-colors" @click.stop="editLinkChip">编辑链接</button>
          <button class="w-full text-left px-4 py-3 text-sm text-danger hover:bg-danger/10 transition-colors" @click.stop="unlinkChip">移除链接</button>
        </template>
      </div>
    </div>

    <!-- 底部面板遮罩（仅触屏）：低于面板(z-50)但高于内容。
         关闭走 closeFromBackdrop：过滤「打开瞬间」触屏补发的合成 click，
         否则短按 T⇄ 只会看到面板闪一下（长按不派发合成 click 反而能保持）。 -->
    <div v-if="actionMenuConfig.isOpen && isCoarsePointer"
         class="nexus-overlay-backdrop fixed inset-0 z-40 bg-black/60"
         @touchstart.passive="armBackdrop($event)" @mousedown="armBackdrop($event)" @click="closeFromBackdrop(() => actionMenuConfig.isOpen = false)"></div>

    <!-- 块操作菜单：触屏 = 底部面板（bottom sheet，Notion 移动端形态）；
         桌面 = 定点 popover，行为不变。两者共用同一份菜单项，只切容器样式。
         注意 .action-menu-popup 同时是桌面端「视口夹取」测量用的选择器（见 openActionMenuAtTouch）。 -->
    <div v-if="actionMenuConfig.isOpen"
         class="fixed z-50 bg-void text-sm overflow-y-auto custom-scrollbar"
         :class="isCoarsePointer
            ? 'action-menu-sheet inset-x-0 border-t border-line shadow-2xl rounded-t-lg pb-[env(safe-area-inset-bottom,0px)]'
            : 'action-menu-popup w-52 border border-line shadow-2xl py-1 rounded-sm max-h-[70vh]'"
         :style="isCoarsePointer ? sheetOverlayStyle : { top: `${actionMenuConfig.y}px`, left: `${actionMenuConfig.x}px` }"
         @touchstart.passive="armOverlayTouch()" @click.capture="guardOverlayClick($event)"
         @click.stop @keydown="onMenuKey">
      <!-- 底部面板的抓取条（仅触屏） -->
      <div v-if="isCoarsePointer" class="w-10 h-1 bg-dim/60 rounded-full mx-auto my-2"></div>
      <!-- 类型搜索（对齐 Notion：输入即筛选块类型，支持键盘 ↑↓/Enter/Esc） -->
      <div class="px-3 py-2 border-b border-line/50">
        <input ref="menuSearchRef" v-model="menuQuery" type="text" placeholder="搜索块类型…"
               class="w-full bg-panel/40 rounded px-2 py-1 text-sm outline-none placeholder:text-dim/70" />
      </div>
      <!-- 转换区块为（按分组展示，搜索时自动过滤） -->
      <div class="px-3 pt-1.5 pb-0.5 text-xs text-dim uppercase tracking-wider font-['Rajdhani',sans-serif]">转换区块为</div>
      <template v-for="grp in filteredGroups" :key="grp.group">
        <div class="px-3 pt-1.5 pb-0.5 text-xs text-dim uppercase tracking-wider font-['Rajdhani',sans-serif]">{{ grp.group }}</div>
        <button v-for="it in grp.items" :key="it.type" :data-mi="it.navIndex"
                class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2"
                :class="[(actionMenuTask?.type === it.type ? 'bg-accent/10 text-accent font-medium' : ''), (menuActiveIndex === it.navIndex ? 'ring-1 ring-accent/60' : '')]"
                @click="handleActionCommand(it.type)">
          <span class="font-['JetBrains_Mono',monospace] text-dim w-6 text-center">{{ it.icon }}</span>{{ it.label }}
        </button>
      </template>
      <div class="border-t border-line/50 my-1"></div>
      <!-- 操作项 -->
      <button v-for="(a, i) in actionMenuActions" :key="a.key" :data-mi="typeNavCount + i"
              class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2"
              :class="[a.disabled ? 'opacity-40 pointer-events-none' : '', a.danger ? 'text-danger hover:bg-danger/10' : '', (menuActiveIndex === typeNavCount + i ? 'ring-1 ring-accent/60' : '')]"
              @click="a.action()">
        <span class="font-['JetBrains_Mono',monospace] text-dim w-6 text-center">{{ a.icon }}</span>{{ a.label }}
      </button>
    </div>

    <!-- ===== 移动端 Notion 式面板组：+ 插入/转换、自有块菜单、全局搜索、Move to ===== -->
    <!-- 「+」插入 / 转换合并面板：@提及、/命令、收键盘、常用块类型、块操作集中在一处，
         避免把 44px 按钮全塞进 412px 宽的键盘工具条导致溢出。 -->
    <div v-if="insertSheet.isOpen" class="nexus-overlay-backdrop fixed inset-0 z-[65] bg-black/60" @touchstart.passive="armBackdrop($event)" @mousedown="armBackdrop($event)" @click="closeFromBackdrop(() => insertSheet.isOpen = false)"></div>
    <div v-if="insertSheet.isOpen" class="nexus-sheet fixed z-[70] inset-x-0 bg-void border-t border-line rounded-t-xl shadow-2xl overflow-y-auto custom-scrollbar pb-[env(safe-area-inset-bottom,0px)]" :style="sheetOverlayStyle" @touchstart.passive="armOverlayTouch()" @click.capture="guardOverlayClick($event)" @click.stop>
      <div class="w-10 h-1 bg-dim/60 rounded-full mx-auto my-2"></div>
      <div class="nexus-sheet-head">插入 / 转换</div>
      <div class="grid grid-cols-4 gap-1 px-3 pb-2">
        <button v-for="q in quickCommands" :key="q.key" @pointerdown.prevent="q.run()"
                class="flex flex-col items-center justify-center gap-0.5 py-2 rounded-sm bg-panel/40 active:bg-panel text-display">
          <span class="text-base font-bold">{{ q.icon }}</span><span class="text-[10px] text-dim">{{ q.label }}</span>
        </button>
      </div>
      <div class="border-t border-line/50"></div>
      <div class="nexus-sheet-head">在下方插入块</div>
      <div class="grid grid-cols-2 gap-1 px-3 pb-2">
        <button v-for="it in INSERT_SHEET_TYPES" :key="it.type" @pointerdown.prevent="insertBlockOfType(it.type)"
                class="flex items-center gap-2 px-3 py-2.5 rounded-sm bg-panel/30 active:bg-panel text-sm text-display text-left">
          <span class="nx-icon">{{ it.icon }}</span>{{ it.label }}
        </button>
      </div>
      <div class="border-t border-line/50"></div>
      <div class="nexus-sheet-head">更多格式（作用于选中文字）</div>
      <div class="grid grid-cols-4 gap-1 px-3 pb-2">
        <button @pointerdown.prevent="runFormatFromSheet('code')" class="py-2 rounded-sm bg-panel/30 active:bg-panel text-xs text-display">&lt;/&gt;</button>
        <button @pointerdown.prevent="runFormatFromSheet('link')" class="py-2 rounded-sm bg-panel/30 active:bg-panel text-xs text-display">链接</button>
        <button @pointerdown.prevent="colorPanel = colorPanel === 'text' ? null : 'text'" class="py-2 rounded-sm bg-panel/30 active:bg-panel text-xs text-display">字色</button>
        <button @pointerdown.prevent="colorPanel = colorPanel === 'bg' ? null : 'bg'" class="py-2 rounded-sm bg-panel/30 active:bg-panel text-xs text-display">高亮</button>
      </div>
      <div v-if="colorPanel" class="flex flex-wrap gap-2 px-4 pb-2">
        <button v-for="c in colorPalette" :key="'ns-'+c.value" @pointerdown.prevent="applyColor(c.value)"
                class="w-9 h-9 rounded-sm border border-line" :style="{ background: c.value }" :title="c.label"></button>
        <button @pointerdown.prevent="applyColor('transparent')" class="w-9 h-9 rounded-sm border border-dim text-xs text-dim">清除</button>
      </div>
      <div class="border-t border-line/50"></div>
      <div class="nexus-sheet-head">当前块</div>
      <button class="nexus-sheet-row" @pointerdown.prevent="openActionMenuForBlock(insertSheet.blockId)"><span class="nx-icon">T⇄</span>转换区块为…</button>
      <button class="nexus-sheet-row" @pointerdown.prevent="openBlockMove(insertSheet.blockId)"><span class="nx-icon">↕</span>移动到…</button>
      <button class="nexus-sheet-row" @pointerdown.prevent="duplicateTask(insertSheet.blockId); insertSheet.isOpen = false"><span class="nx-icon">⧉</span>复制块</button>
      <button class="nexus-sheet-row text-danger" @pointerdown.prevent="deleteCurrentBlock(insertSheet.blockId)"><span class="nx-icon">✕</span>删除块</button>
    </div>

    <!-- 长按块 / 工具条「⋯」：自有块菜单（Duplicate / Move to / Turn into / Delete）。
         系统 ActionMode 只在已有文字选区时保留，避免长按时两套菜单并存。 -->
    <div v-if="blockMenu.isOpen" class="nexus-overlay-backdrop fixed inset-0 z-[65] bg-black/60" @touchstart.passive="armBackdrop($event)" @mousedown="armBackdrop($event)" @click="closeFromBackdrop(() => blockMenu.isOpen = false)"></div>
    <div v-if="blockMenu.isOpen" class="nexus-sheet fixed z-[70] inset-x-0 bg-void border-t border-line rounded-t-xl shadow-2xl overflow-y-auto custom-scrollbar pb-[env(safe-area-inset-bottom,0px)]" :style="sheetOverlayStyle" @touchstart.passive="armOverlayTouch()" @click.capture="guardOverlayClick($event)" @click.stop>
      <div class="w-10 h-1 bg-dim/60 rounded-full mx-auto my-2"></div>
      <div class="nexus-sheet-head">块操作</div>
      <div v-if="blockMenuTask" class="px-4 pb-2 text-xs text-dim truncate">{{ plainText(blockMenuTask.content || '').slice(0, 60) || '（空块）' }}</div>
      <button class="nexus-sheet-row" @pointerdown.prevent="duplicateBlockFromMenu()"><span class="nx-icon">⧉</span>复制块（Duplicate）</button>
      <button class="nexus-sheet-row" @pointerdown.prevent="openBlockMove(blockMenu.blockId)"><span class="nx-icon">↕</span>移动到…（Move to）</button>
      <button class="nexus-sheet-row" @pointerdown.prevent="openActionMenuForBlock(blockMenu.blockId)"><span class="nx-icon">T⇄</span>转换为…（Turn into）</button>
      <button class="nexus-sheet-row" @pointerdown.prevent="copyBlockText()"><span class="nx-icon">⎘</span>复制块文本</button>
      <div class="border-t border-line/50"></div>
      <button class="nexus-sheet-row" @pointerdown.prevent="moveBlock(blockMenu.blockId, -1)"><span class="nx-icon">↑</span>上移一格</button>
      <button class="nexus-sheet-row" @pointerdown.prevent="moveBlock(blockMenu.blockId, 1)"><span class="nx-icon">↓</span>下移一格</button>
      <button class="nexus-sheet-row text-danger" @pointerdown.prevent="deleteCurrentBlock(blockMenu.blockId)"><span class="nx-icon">✕</span>删除块</button>
    </div>

    <!-- 块 Move to：一次到位地整理长文档，替代「一次一格」的上下移与手机上缺失的拖拽手柄 -->
    <div v-if="blockMoveOpen.isOpen" class="nexus-overlay-backdrop fixed inset-0 z-[65] bg-black/60" @touchstart.passive="armBackdrop($event)" @mousedown="armBackdrop($event)" @click="closeFromBackdrop(() => blockMoveOpen.isOpen = false)"></div>
    <div v-if="blockMoveOpen.isOpen" class="nexus-sheet fixed z-[70] inset-x-0 bg-void border-t border-line rounded-t-xl shadow-2xl overflow-y-auto custom-scrollbar pb-[env(safe-area-inset-bottom,0px)]" :style="sheetOverlayStyle" @touchstart.passive="armOverlayTouch()" @click.capture="guardOverlayClick($event)" @click.stop>
      <div class="w-10 h-1 bg-dim/60 rounded-full mx-auto my-2"></div>
      <div class="nexus-sheet-head">把块移动到…</div>
      <button class="nexus-sheet-row" @click="moveBlockTo('start')"><span class="nx-icon">⇤</span>移到文档最前</button>
      <button class="nexus-sheet-row" @click="moveBlockTo('end')"><span class="nx-icon">⇥</span>移到文档最后</button>
      <div class="border-t border-line/50"></div>
      <div class="nexus-sheet-head">放在某个块之后</div>
      <div class="overflow-y-auto custom-scrollbar" :style="sheetListStyle">
        <button v-for="b in blockMoveTargets" :key="'bm-'+b.id" class="nexus-sheet-row" @click="moveBlockTo(b.id)">
          <span class="nx-icon">·</span><span class="truncate">{{ b.label }}</span>
        </button>
      </div>
    </div>

    <!-- 页面 Move to：把页面挂到别的父级 / 顶层，手机上无需展开树拖拽 -->
    <div v-if="pageMoveOpen" class="nexus-overlay-backdrop fixed inset-0 z-[65] bg-black/60" @touchstart.passive="armBackdrop($event)" @mousedown="armBackdrop($event)" @click="closeFromBackdrop(() => pageMoveOpen = false)"></div>
    <div v-if="pageMoveOpen" class="nexus-sheet fixed z-[70] inset-x-0 bg-void border-t border-line rounded-t-xl shadow-2xl overflow-y-auto custom-scrollbar pb-[env(safe-area-inset-bottom,0px)]" :style="sheetOverlayStyle" @touchstart.passive="armOverlayTouch()" @click.capture="guardOverlayClick($event)" @click.stop>
      <div class="w-10 h-1 bg-dim/60 rounded-full mx-auto my-2"></div>
      <div class="nexus-sheet-head">把「{{ activePage?.title || '无标题' }}」移动到…</div>
      <button class="nexus-sheet-row" @click="moveActivePageUnder(null)"><span class="nx-icon">⌂</span>顶层（根页面）</button>
      <div class="border-t border-line/50"></div>
      <div class="nexus-sheet-head">成为某个页面的子页</div>
      <div class="overflow-y-auto custom-scrollbar" :style="sheetListStyle">
        <button v-for="p in pageMoveTargets" :key="'pm-'+p.id" class="nexus-sheet-row" @click="moveActivePageUnder(p.id)">
          <span class="nx-icon">{{ p.icon || '📄' }}</span><span class="truncate">{{ p.title || '无标题' }}</span>
        </button>
        <div v-if="!pageMoveTargets.length" class="text-xs text-dim py-4 text-center">没有可作为父级的其它页面</div>
      </div>
    </div>

    <!-- 全局搜索（移动端内容页）：全文搜索 + 最近访问 + 收藏，复用侧栏同一份数据与结果 -->
    <div v-if="searchSheetOpen" class="nexus-search-sheet fixed inset-0 z-[70] bg-void flex flex-col" :style="fullOverlayStyle" @touchstart.passive="armOverlayTouch()" @click.capture="guardOverlayClick($event)" @click.stop>
      <div class="pt-safe px-3 pb-2 flex items-center gap-2 border-b border-line shrink-0">
        <svg class="w-4 h-4 text-dim shrink-0" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><circle cx="11" cy="11" r="8"></circle><line x1="21" y1="21" x2="16.65" y2="16.65"></line></svg>
        <input ref="searchInputRef" v-model="searchQuery" type="text" placeholder="搜索标题或正文…"
               class="flex-1 bg-transparent outline-none py-2.5 text-sm text-display placeholder:text-dim/70" />
        <button @click="searchSheetOpen = false" class="shrink-0 px-2 py-2 text-sm text-accent">取消</button>
      </div>
      <div class="flex-1 overflow-y-auto custom-scrollbar px-2 py-2">
        <template v-if="searchQuery.trim()">
          <div v-if="searchResults.length === 0" class="text-xs text-dim py-6 text-center">无匹配结果</div>
          <button v-for="r in searchResults" :key="'ss-'+r.page.id" @click="pickSearchHit(r.page.id)" class="w-full text-left px-3 py-3 rounded-sm active:bg-panel/60">
            <div class="text-sm text-display truncate" v-html="r.isTitleHit ? r.snippet : (r.page.title || '无标题')"></div>
            <div v-if="!r.isTitleHit && r.snippet" class="text-xs text-dim truncate mt-0.5" v-html="r.snippet"></div>
          </button>
        </template>
        <template v-else>
          <template v-if="recentPages.length">
            <div class="nexus-sheet-head">最近访问</div>
            <button v-for="p in recentPages" :key="'sr-'+p.id" class="nexus-sheet-row" @click="pickSearchHit(p.id)">
              <span class="nx-icon">{{ p.icon || '🕘' }}</span><span class="truncate">{{ p.title || '无标题' }}</span>
            </button>
          </template>
          <template v-if="favoritePages.length">
            <div class="nexus-sheet-head">收藏</div>
            <button v-for="p in favoritePages" :key="'sf-'+p.id" class="nexus-sheet-row" @click="pickSearchHit(p.id)">
              <span class="nx-icon">★</span><span class="truncate">{{ p.title || '无标题' }}</span>
            </button>
          </template>
          <div v-if="!recentPages.length && !favoritePages.length" class="text-xs text-dim py-6 text-center">输入关键词搜索所有页面标题与正文</div>
        </template>
      </div>
    </div>

    <!-- 页面「···」菜单：触屏 bottom sheet / 桌面 popover（复用块菜单双形态范式）。
         收拢页面级操作——导出 / 收藏 / 新建子页 / 重命名 / 删除。 -->
    <div v-if="pageMenuConfig.isOpen" class="nexus-overlay-backdrop fixed inset-0 z-40" :class="isCoarsePointer ? 'bg-black/60' : 'bg-transparent'" @touchstart.passive="armBackdrop($event)" @mousedown="armBackdrop($event)" @click="closeFromBackdrop(closePageMenu)"></div>
    <div v-if="pageMenuConfig.isOpen && activePage"
         class="fixed z-50 bg-void text-sm overflow-y-auto custom-scrollbar"
         :class="isCoarsePointer
            ? 'action-menu-sheet inset-x-0 border-t border-line shadow-2xl rounded-t-lg pb-[env(safe-area-inset-bottom,0px)]'
            : 'action-menu-popup w-52 border border-line shadow-2xl py-1 rounded-sm max-h-[70vh]'"
         :style="isCoarsePointer ? sheetOverlayStyle : { top: `${pageMenuConfig.y}px`, left: `${pageMenuConfig.x}px` }"
         @touchstart.passive="armOverlayTouch()" @click.capture="guardOverlayClick($event)" @click.stop>
      <div v-if="isCoarsePointer" class="w-10 h-1 bg-dim/60 rounded-full mx-auto my-2"></div>
      <button class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2" @click="exportMarkdown(); closePageMenu()">
        <span class="font-['JetBrains_Mono',monospace] text-dim">↓</span> 导出为 Markdown
      </button>
      <button v-if="!activePage.isTemplate" class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2" @click="saveAsTemplate(); closePageMenu()">
        <span class="font-['JetBrains_Mono',monospace] text-dim">⛶</span> 存为模板
      </button>
      <button class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2" @click="toggleFavorite(activePage.id); closePageMenu()">
        <span class="font-['JetBrains_Mono',monospace] text-dim">★</span> {{ activePage.isFavorite ? '取消收藏' : '收藏' }}
      </button>
      <button class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2" @click="createPage(activePage.id); closePageMenu()">
        <span class="font-['JetBrains_Mono',monospace] text-dim">+</span> 新建子页面
      </button>
      <!-- Move to：手机上没有侧栏树拖拽，改层级 / 挪到别的父页面只能靠这里 -->
      <button class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2" @click="closePageMenu(); markOverlayOpen(); pageMoveOpen = true">
        <span class="font-['JetBrains_Mono',monospace] text-dim">↕</span> 移动到…
      </button>
      <button class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2" @click="focusTitle(); closePageMenu()">
        <span class="font-['JetBrains_Mono',monospace] text-dim">✎</span> 重命名
      </button>
      <button v-if="pages.length > 1" class="w-full text-left px-4 py-1.5 hover:bg-danger/10 transition-colors text-danger flex items-center gap-2" @click="deletePage(activePage.id); closePageMenu()">
        <span class="font-['JetBrains_Mono',monospace] text-danger">✕</span> 删除页面
      </button>
      <button v-if="backlinks.length" class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2" @click="openBacklinks(); closePageMenu()">
        <span class="font-['JetBrains_Mono',monospace] text-dim">↩</span> 反向链接 ({{ backlinks.length }})
      </button>
      <button class="w-full text-left px-4 py-1.5 hover:bg-panel/50 transition-colors flex items-center gap-2" @click="openPageHistory(); closePageMenu()">
        <span class="font-['JetBrains_Mono',monospace] text-dim">⏱</span> 历史版本
      </button>
    </div>

    <!-- Notion 导入向导：解析预览页面树 → 勾选 → 导入。复用 bottom sheet / 弹窗双形态。
         解决「选完 ZIP 静默新建一堆页面、用户毫无掌控」的问题。 -->
    <div v-if="importWizardOpen" class="fixed inset-0 z-[70] flex items-end md:items-center justify-center">
      <div class="absolute inset-0 bg-black/70" @click="closeNotionImportWizard"></div>
      <div class="relative w-full md:w-[480px] bg-void border border-line shadow-2xl flex flex-col"
           :class="isCoarsePointer ? 'rounded-t-xl border-b-0 max-h-[85vh] pb-[env(safe-area-inset-bottom,0px)]' : 'rounded-md max-h-[80vh]'">
        <div v-if="isCoarsePointer" class="flex justify-center pt-2 pb-1 shrink-0"><div class="w-10 h-1 rounded-full bg-dim/60"></div></div>
        <div class="flex items-center justify-between px-4 py-3 border-b border-line shrink-0">
          <span class="font-['JetBrains_Mono',monospace] text-sm text-display tracking-wider">从 Notion 导入</span>
          <button class="w-11 h-11 md:w-8 md:h-8 flex items-center justify-center rounded-sm text-dim hover:text-display hover:bg-panel transition-colors" @click="closeNotionImportWizard" title="关闭">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
          </button>
        </div>
        <div class="flex-1 overflow-y-auto custom-scrollbar px-4 py-3 text-sm">
          <!-- 未选择文件 -->
          <div v-if="!importPreview && !importLoading && !importResult" class="space-y-3">
            <p class="text-muted leading-snug">选择 Notion 的「Markdown &amp; CSV」导出 <code class="text-accent font-['JetBrains_Mono',monospace]">.zip</code>（<span class="text-accent">可一次多选多个</span>，按文件分组预览），解析后会列出将创建的页面，确认再导入（不会改动你已有的内容）。<span class="text-warn">同名页面默认不勾选（含多个文件间的同名，仅保留第一份），需要创建副本时手动勾选即可。</span></p>
            <!-- 图片质量：必须选文件**之前**定好——图片在解析那一步就落库了，事后改不生效 -->
            <div class="space-y-1">
              <div class="flex items-center gap-2">
                <span class="text-xs text-dim shrink-0">图片质量</span>
                <div class="flex rounded-sm border border-line overflow-hidden">
                  <button @click="setImportImageMode('compressed')" class="px-3 h-9 md:h-7 text-xs font-['JetBrains_Mono',monospace] transition-colors"
                          :class="importImageMode === 'compressed' ? 'bg-accent text-onaccent' : 'text-dim hover:text-display'">压缩</button>
                  <button @click="setImportImageMode('original')" class="px-3 h-9 md:h-7 text-xs font-['JetBrains_Mono',monospace] transition-colors"
                          :class="importImageMode === 'original' ? 'bg-accent text-onaccent' : 'text-dim hover:text-display'">原图</button>
                </div>
              </div>
              <p class="text-[11px] text-dim leading-snug">
                <template v-if="importImageMode === 'original'">原图：一个字节都不动，就是 ZIP 里那个文件（最清晰，但 10 张扫板书页约 35 MB）。</template>
                <template v-else>压缩：缩到最长边 1600px 再压成 JPEG（约 3 MB），但原图会缩小到 1/3，带小字的图会发虚。</template>
              </p>
            </div>
            <!-- 重复文档处理：常驻选项（持久化）。开启 → 重新导入直接覆盖已有同名页，跳过逐页选择 -->
            <div class="space-y-1">
              <label class="flex items-start gap-2 cursor-pointer select-none" @click="setImportOverwrite(!importOverwrite)">
                <span class="mt-0.5 w-4 h-4 shrink-0 flex items-center justify-center border rounded-sm"
                      :class="importOverwrite ? 'bg-accent border-accent text-onaccent' : 'border-dim'">
                  <svg v-if="importOverwrite" width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"></polyline></svg>
                </span>
                <span class="text-xs leading-snug" :class="importOverwrite ? 'text-warn' : 'text-dim'"><strong class="font-bold">自动覆盖</strong>已存在的重复文档（直接替换，跳过逐页选择）。适合「导出 ZIP → 再导入还原」的无损往返。</span>
              </label>
            </div>
            <button @click="importFileInput?.click()" class="h-11 md:h-9 px-4 flex items-center justify-center rounded-sm bg-surface border border-line text-accent hover:border-accent active:bg-panel transition-colors text-xs font-['JetBrains_Mono',monospace]">选择 ZIP 文件（可多选）</button>
          </div>
          <!-- 解析中 -->
          <div v-else-if="importLoading && !importPreview" class="py-10 text-center text-dim font-['JetBrains_Mono',monospace]">正在解析 ZIP…</div>
          <!-- 预览页面树（多文件按来源分组） -->
          <div v-else-if="importPreview" class="space-y-2">
            <div class="flex items-center justify-between">
              <span class="text-xs text-dim">将导入 {{ importSelected.size }} / {{ importPreview.pages.length }} 个页面<template v-if="importPreview.sources.filter(s => s.count > 0).length > 1">（来自 {{ importPreview.sources.filter(s => s.count > 0).length }} 个文件）</template><template v-if="importPreview.imageFailures">，{{ importPreview.imageFailures }} 张图片待后台下载</template></span>
              <button @click="toggleImportSelectAll" class="text-xs text-accent font-['JetBrains_Mono',monospace]">{{ importSelected.size === importPreview.pages.length ? '全不选' : '全选' }}</button>
            </div>
            <!-- 重复文档处理：常驻开关（持久化，与上方选项区同一状态）。开启 → 重新导入直接覆盖已有同名页 -->
            <label class="flex items-start gap-2 px-1 cursor-pointer select-none" @click="setImportOverwrite(!importOverwrite)">
              <span class="mt-0.5 w-4 h-4 shrink-0 flex items-center justify-center border rounded-sm"
                    :class="importOverwrite ? 'bg-accent border-accent text-onaccent' : 'border-dim'">
                <svg v-if="importOverwrite" width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"></polyline></svg>
              </span>
              <span class="text-xs leading-snug" :class="importOverwrite ? 'text-warn' : 'text-dim'">
                <strong class="font-bold">自动覆盖</strong>已存在的重复文档（直接替换，跳过逐页选择）。
                <template v-if="importConflictIds.size > 0">本批有 {{ importConflictIds.size }} 个与现有库重复{{ importOverwrite ? '，将直接替换' : '，默认不导入（不会造副本）' }}。</template>
                <template v-else>适合「导出 ZIP → 再导入还原」的无损往返。</template>
              </span>
            </label>
            <!-- 图片落库校验失败告警：明确告诉用户哪几张没存上，避免导入后破图却不自知 -->
            <div v-if="importPreview.imageVerifyFailures > 0" class="rounded-sm bg-danger/10 border border-danger/40 text-danger text-xs leading-snug px-3 py-2">
              <div class="font-bold">⚠ {{ importPreview.imageVerifyFailures }} 张图片没能存入本地存储，刷新后会丢失（破图）。</div>
              <div class="mt-1 text-danger/90">建议：重新导入该 ZIP；若仍失败，请检查浏览器存储空间 / 是否开启了"退出时清除数据"、或换了非无痕窗口再试。</div>
              <div v-if="importPreview.verifyFailures.length" class="mt-1 font-['JetBrains_Mono',monospace] text-danger/80 break-all">
                涉及：{{ importPreview.verifyFailures.slice(0, 6).map(v => `《${v.title || '无标题'}》第${v.block}块`).join('、') }}<template v-if="importPreview.verifyFailures.length > 6"> 等{{ importPreview.verifyFailures.length }}处</template>
              </div>
            </div>
            <div class="space-y-3">
              <div v-for="g in importGroups" :key="g.file">
                <!-- 多文件或该文件解析出错时显示来源标题；单文件成功则保持简洁不显示 -->
                <div v-if="importGroups.length > 1 || g.error" class="flex items-center justify-between px-1 mb-1 gap-2">
                  <span class="text-[11px] font-['JetBrains_Mono',monospace] text-dim truncate">{{ g.file }}</span>
                  <span v-if="g.error" class="text-[10px] text-danger font-['JetBrains_Mono',monospace] shrink-0">{{ g.error }}</span>
                  <span v-else class="text-[10px] text-dim font-['JetBrains_Mono',monospace] shrink-0">{{ g.pages.length }} 页</span>
                </div>
                <div class="space-y-0.5">
                  <div v-for="p in g.pages" :key="p.id" @click="toggleImportSelect(p.id)"
                       class="flex items-center gap-2 px-2 py-1.5 rounded-sm cursor-pointer transition-colors"
                       :class="importSelected.has(p.id) ? 'bg-panel/60' : 'hover:bg-panel/30'"
                       :style="{ paddingLeft: `${importDepth(p) * 0.75 + 0.5}rem` }">
                    <span class="w-4 h-4 shrink-0 flex items-center justify-center border rounded-sm"
                          :class="importSelected.has(p.id) ? 'bg-accent border-accent text-onaccent' : 'border-dim'">
                      <svg v-if="importSelected.has(p.id)" width="10" height="10" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="4" stroke-linecap="round" stroke-linejoin="round"><polyline points="20 6 9 17 4 12"></polyline></svg>
                    </span>
                    <span class="text-sm text-display truncate">{{ p.title || '无标题' }}</span>
                    <span v-if="importConflictIds.has(p.id)" class="text-[10px] text-warn font-['JetBrains_Mono',monospace] shrink-0">已存在</span>
                    <span class="text-[10px] text-dim font-['JetBrains_Mono',monospace] shrink-0">{{ (p.tasks?.length ?? 0) }} 块</span>
                  </div>
                </div>
              </div>
            </div>
          </div>
          <!-- 导入结果：不只是甩一句 toast，而是说清「进了什么、哪几张没成」，且能一键跳到出问题的那一块 -->
          <div v-else-if="importResult" class="space-y-3">
            <div class="flex items-baseline gap-2">
              <span class="text-sm text-display">已导入 {{ importResult.pages }} 个页面</span>
              <span class="text-xs text-dim font-['JetBrains_Mono',monospace]">· {{ importResult.blocks }} 个块<template v-if="importResult.overwritten > 0"> · 覆盖 {{ importResult.overwritten }} 个同名页</template><template v-if="importResult.reclaimed > 0"> · 回收 {{ importResult.reclaimed }} 张旧图</template></span>
            </div>
            <div class="flex flex-wrap gap-x-3 gap-y-1 text-xs font-['JetBrains_Mono',monospace]">
              <span v-if="importResult.recovered > 0" class="text-accent">{{ importResult.recovered }} 张图片后台补存成功</span>
              <span v-if="importResult.pending > 0" class="text-warn">{{ importResult.pending }} 张仍是外链</span>
              <span v-if="importResult.issues.length > 0" class="text-danger">{{ importResult.issues.length }} 张没存上</span>
            </div>
            <!-- 缺失明细：可点，直接跳到那一块 -->
            <div v-if="importResult.issues.length > 0" class="rounded-sm bg-danger/10 border border-danger/40 px-3 py-2">
              <div class="text-danger text-xs font-bold">⚠ 下面这些图刷新后会丢失，点条目可直接跳到那一块：</div>
              <div class="mt-1.5 space-y-0.5">
                <button v-for="iss in importResult.issues.slice(0, 8)" :key="iss.pageId + '-' + iss.block"
                        @click="gotoImportIssue(iss)"
                        class="block w-full text-left text-xs font-['JetBrains_Mono',monospace] text-danger/90 hover:text-danger hover:underline truncate">
                  《{{ iss.title || '无标题' }}》第{{ iss.block }}块
                </button>
              </div>
              <div v-if="importResult.issues.length > 8" class="mt-1 text-[11px] text-danger/70 font-['JetBrains_Mono',monospace]">…等 {{ importResult.issues.length }} 处</div>
            </div>
            <!-- 根页面入口：多文件导入时可能有多个根，块数最多的是主入口 -->
            <div v-if="importResult.roots.length > 0" class="space-y-0.5">
              <div class="text-[11px] text-dim font-['JetBrains_Mono',monospace] uppercase tracking-wider">导入的顶层页面</div>
              <button v-for="r in importResult.roots.slice(0, 8)" :key="r.id" @click="gotoImportedPage(r.id)"
                      class="w-full flex items-center justify-between px-2 py-1.5 rounded-sm text-left hover:bg-panel/50 transition-colors">
                <span class="text-sm text-display truncate">{{ r.title || '无标题' }}</span>
                <span class="text-[10px] text-dim font-['JetBrains_Mono',monospace] shrink-0">{{ r.blocks }} 块</span>
              </button>
            </div>
          </div>
          <p v-if="importWizardMsg" class="mt-3 text-xs font-['JetBrains_Mono',monospace]" :class="importLoading ? 'text-dim' : 'text-warn'">{{ importWizardMsg }}</p>
          <input ref="importFileInput" type="file" accept=".zip,application/zip" multiple class="hidden" @change="onImportFilePicked" />
        </div>
        <div v-if="importResult" class="flex items-center gap-2 px-4 py-3 border-t border-line shrink-0">
          <button @click="gotoImportedPage(importResult.roots[0]?.id ?? '')"
                  class="flex-1 h-11 md:h-9 flex items-center justify-center rounded-sm bg-surface border border-accent text-accent hover:bg-panel active:bg-panel transition-colors text-xs font-['JetBrains_Mono',monospace]">
            查看<template v-if="importResult.roots[0]">「{{ importResult.roots[0].title || '无标题' }}」</template>
          </button>
          <button @click="closeNotionImportWizard" class="h-11 md:h-9 px-4 flex items-center justify-center rounded-sm bg-surface border border-line text-dim hover:text-display transition-colors text-xs font-['JetBrains_Mono',monospace]">完成</button>
        </div>
        <div v-else-if="importPreview" class="flex items-center gap-2 px-4 py-3 border-t border-line shrink-0">
          <button @click="confirmNotionImport" :disabled="importLoading || importSelected.size === 0"
                  class="flex-1 h-11 md:h-9 flex items-center justify-center rounded-sm bg-surface border border-accent text-accent hover:bg-panel active:bg-panel transition-colors text-xs font-['JetBrains_Mono',monospace] disabled:opacity-40">
            导入所选 ({{ importSelected.size }})
          </button>
          <button @click="closeNotionImportWizard" class="h-11 md:h-9 px-4 flex items-center justify-center rounded-sm bg-surface border border-line text-dim hover:text-display transition-colors text-xs font-['JetBrains_Mono',monospace]">取消</button>
        </div>
      </div>
    </div>

    <!-- 回收站面板：恢复 / 彻底删除已删除页面。复用 bottom sheet / 弹窗双形态 -->
    <div v-if="trashOpen" class="fixed inset-0 z-[70] flex items-end md:items-center justify-center">
      <div class="absolute inset-0 bg-black/70" @click="closeTrash"></div>
      <div class="relative w-full md:w-[480px] bg-void border border-line shadow-2xl flex flex-col"
           :class="isCoarsePointer ? 'rounded-t-xl border-b-0 max-h-[80vh] pb-[env(safe-area-inset-bottom,0px)]' : 'rounded-md max-h-[75vh]'">
        <div v-if="isCoarsePointer" class="flex justify-center pt-2 pb-1 shrink-0"><div class="w-10 h-1 rounded-full bg-dim/60"></div></div>
        <div class="flex items-center justify-between px-4 py-3 border-b border-line shrink-0">
          <span class="font-['JetBrains_Mono',monospace] text-sm text-display tracking-wider">回收站</span>
          <div class="flex items-center gap-2">
            <button v-if="trashedPages.length" @click="emptyTrash" class="text-xs text-danger font-['JetBrains_Mono',monospace] hover:underline">清空</button>
            <button class="w-11 h-11 md:w-8 md:h-8 flex items-center justify-center rounded-sm text-dim hover:text-display hover:bg-panel transition-colors" @click="closeTrash" title="关闭">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
            </button>
          </div>
        </div>
        <div class="flex-1 overflow-y-auto custom-scrollbar px-4 py-3 text-sm">
          <div v-if="trashedPages.length === 0" class="py-10 text-center text-dim">回收站为空</div>
          <div v-else class="space-y-1">
            <div v-for="p in trashedPages" :key="p.id" class="flex items-center justify-between gap-2 px-2 py-2 rounded-sm hover:bg-panel/40">
              <div class="flex items-center gap-2 min-w-0">
                <span v-if="p.icon" class="shrink-0">{{ p.icon }}</span>
                <svg v-else class="w-4 h-4 shrink-0 text-dim" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline></svg>
                <span class="text-sm text-display truncate">{{ p.title || '无标题' }}</span>
              </div>
              <div class="flex items-center gap-1 shrink-0">
                <button @click="restorePage(p.id)" class="px-2 py-1 text-xs text-accent font-['JetBrains_Mono',monospace] hover:underline">恢复</button>
                <button @click="purgePage(p.id)" class="px-2 py-1 text-xs text-danger font-['JetBrains_Mono',monospace] hover:underline">彻底删除</button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 反向链接面板：哪些页面引用了当前页（复用 backlinks computed）。bottom sheet / 弹窗双形态 -->
    <div v-if="backlinksOpen" class="fixed inset-0 z-[70] flex items-end md:items-center justify-center">
      <div class="absolute inset-0 bg-black/70" @click="closeBacklinks"></div>
      <div class="relative w-full md:w-[480px] bg-void border border-line shadow-2xl flex flex-col"
           :class="isCoarsePointer ? 'rounded-t-xl border-b-0 max-h-[80vh] pb-[env(safe-area-inset-bottom,0px)]' : 'rounded-md max-h-[75vh]'">
        <div v-if="isCoarsePointer" class="flex justify-center pt-2 pb-1 shrink-0"><div class="w-10 h-1 rounded-full bg-dim/60"></div></div>
        <div class="flex items-center justify-between px-4 py-3 border-b border-line shrink-0">
          <span class="font-['JetBrains_Mono',monospace] text-sm text-display tracking-wider">反向链接</span>
          <button class="w-11 h-11 md:w-8 md:h-8 flex items-center justify-center rounded-sm text-dim hover:text-display hover:bg-panel transition-colors" @click="closeBacklinks" title="关闭">
            <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
          </button>
        </div>
        <div class="flex-1 overflow-y-auto custom-scrollbar px-4 py-3 text-sm">
          <div v-if="backlinks.length === 0" class="py-10 text-center text-dim">没有被其它页面链接到</div>
          <div v-else class="space-y-1">
            <div v-for="b in backlinks" :key="b.page.id" @click="selectPage(b.page.id); closeBacklinks()"
                 class="px-2 py-2 rounded-sm cursor-pointer hover:bg-panel/50 transition-colors">
              <div class="flex items-center gap-2">
                <span v-if="b.page.icon" class="shrink-0">{{ b.page.icon }}</span>
                <svg v-else class="w-4 h-4 shrink-0 text-dim" fill="none" viewBox="0 0 24 24" stroke="currentColor" stroke-width="2"><path d="M14 2H6a2 2 0 0 0-2 2v16a2 2 0 0 0 2 2h12a2 2 0 0 0 2-2V8z"></path><polyline points="14 2 14 8 20 8"></polyline></svg>
                <span class="text-sm text-display truncate">{{ b.page.title || '无标题' }}</span>
              </div>
              <div class="text-xs text-dim truncate pl-6 mt-0.5">{{ b.excerpt }}</div>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 页面历史版本面板：本地快照，可恢复 / 删除。bottom sheet / 弹窗双形态 -->
    <div v-if="historyOpen" class="fixed inset-0 z-[70] flex items-end md:items-center justify-center">
      <div class="absolute inset-0 bg-black/70" @click="closePageHistory"></div>
      <div class="relative w-full md:w-[480px] bg-void border border-line shadow-2xl flex flex-col"
           :class="isCoarsePointer ? 'rounded-t-xl border-b-0 max-h-[80vh] pb-[env(safe-area-inset-bottom,0px)]' : 'rounded-md max-h-[75vh]'">
        <div v-if="isCoarsePointer" class="flex justify-center pt-2 pb-1 shrink-0"><div class="w-10 h-1 rounded-full bg-dim/60"></div></div>
        <div class="flex items-center justify-between px-4 py-3 border-b border-line shrink-0">
          <span class="font-['JetBrains_Mono',monospace] text-sm text-display tracking-wider">历史版本</span>
          <div class="flex items-center gap-2">
            <button v-if="hasLegacyVersions" @click="migrateHistory" :disabled="historyMigrating"
                    class="text-xs text-accent font-['JetBrains_Mono',monospace] hover:underline disabled:opacity-50"
                    title="老版本只存在本机的历史，一键上传到云端供其它设备查看">
              {{ historyMigrating ? '上传中…' : '⬆ 上传本机历史' }}
            </button>
            <button v-if="pageVersions.length" @click="clearHistory" class="text-xs text-danger font-['JetBrains_Mono',monospace] hover:underline">清空</button>
            <button class="w-11 h-11 md:w-8 md:h-8 flex items-center justify-center rounded-sm text-dim hover:text-display hover:bg-panel transition-colors" @click="closePageHistory" title="关闭">
              <svg width="16" height="16" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.5" stroke-linecap="round"><line x1="18" y1="6" x2="6" y2="18"></line><line x1="6" y1="6" x2="18" y2="18"></line></svg>
            </button>
          </div>
        </div>
        <div class="flex-1 overflow-y-auto custom-scrollbar px-4 py-3 text-sm">
          <div v-if="pageVersions.length === 0" class="py-10 text-center text-dim">暂无历史版本<br><span class="text-xs">编辑页面后会自动定时存档</span></div>
          <div v-else class="space-y-1">
            <div v-for="(v, i) in [...pageVersions].reverse()" :key="v.id || v.ts" class="flex items-center justify-between gap-2 px-2 py-2 rounded-sm hover:bg-panel/40">
              <div class="min-w-0">
                <div class="text-sm text-display truncate">{{ v.title || '无标题' }}</div>
                <div class="text-xs text-dim font-['JetBrains_Mono',monospace]">{{ formatVersionTime(v.ts) }} · {{ v.tasks?.length ?? 0 }} 块<template v-if="i === 0"> · 最新</template></div>
              </div>
              <div class="flex items-center gap-1 shrink-0">
                <button @click="restoreVersion(v)" class="px-2 py-1 text-xs text-accent font-['JetBrains_Mono',monospace] hover:underline">恢复</button>
                <button @click="deleteVersion(v.ts, v.id)" class="px-2 py-1 text-xs text-danger font-['JetBrains_Mono',monospace] hover:underline">删除</button>
              </div>
            </div>
          </div>
        </div>
      </div>
    </div>

    <!-- 文档图标选择器（侧边栏与标题区共用） -->
    <PageIconPicker v-if="iconPicker"
                    :current="pages.find(p => p.id === iconPicker!.pageId)?.icon"
                    :anchor-el="iconPicker!.anchorEl"
                    @select="setPageIcon"
                    @remove="removePageIcon"
                    @close="closeIconPicker" />

    <!-- 页眉封面选择器 -->
    <PageCoverPicker v-if="coverAnchorEl"
                     :current="activePage?.cover"
                     :anchor-el="coverAnchorEl"
                     :used-photo-ids="usedCoverPhotoIds"
                     @select="setCover"
                     @remove="removeCover"
                     @close="closeCoverPicker" />

  </div>
</template>

<script setup lang="ts">
import {computed, nextTick, onMounted, onUnmounted, reactive, ref, watch} from 'vue';
import {
  dataVersion, markDirty, markStructureDirty, onlineDevices, syncStatus, lastAuthError,
  retrySync, setStorageWarning, initSync, flushPendingSave, setReconcilePage,
  closeSync, writePrevIds, writePagePrevIds, previewNotionZip, commitImportPages,
  type PageVersion, getPageHistory, deletePageVersion, clearPageHistory, migrateLocalHistory,
  sessionState, reportSession, type SessionState,
  restorePageVersion, applyAuthoritativeRestore,
} from '../composables/useSync';
import {
  attachYjsDualWrite, detachYjsDualWrite, dualWriteBlock,
} from '../composables/yjsDualWrite';
import {
  isYjsCutoverEnabled, cutoverReady, attachYjsCutover, detachYjsCutover, getCutoverHandle,
} from '../composables/yjsCutover';
import YjsBlockContent from '../components/YjsBlockContent.vue';
import {installNativeBridge, setNativeListAtTop, setNativePullRefresh} from '../composables/nativeBridge';
import {App} from '@capacitor/app';
import {useMobileInput} from '../composables/useMobileInput';
import {newBlockId, newPageId} from '../composables/ids';
import {randomEmoji} from '../composables/emoji';
import {getAsset, isAssetRef, resolveAsset, saveImageAsset, warmAssets} from '../composables/assets';
import {hasNotionIdSuffix, stripNotionId} from '../composables/zipImport';
import {blockContentKey, docFingerprint, findLeadingTitleEcho, planDuplicatePages, planWronglyKilledBlocks} from '../composables/importMerge';
import type {CoverMeta} from '../composables/imageProviders';
import {fetchRandomCover} from '../composables/providerRegistry';
import SettingsPanel from './SettingsPanel.vue';
import PageIconPicker from './PageIconPicker.vue';
import PageCoverPicker, {COVER_GRADIENTS} from './PageCoverPicker.vue';

// === 数据结构 ===
interface Task {
  id: string;
  type: string;
  content: string;
  completed: boolean;
  indentLevel?: number;
  payload?: any;
  prevId?: string | null;
  deletedAt?: number;   // 块级墓碑时间戳（ms）。整页替换/去重时被换掉的旧块打此戳随同步上推
  updatedAt?: number;   // 客户端生成的时间戳（ms），供块级 LWW 合并
}
interface Page { id: string; title: string; tasks: Task[]; parentId: string | null; isFavorite: boolean; isExpanded: boolean; updatedAt?: number; icon?: string; cover?: string; coverPos?: number; coverMeta?: CoverMeta; deletedAt?: number; isTemplate?: boolean; prevId?: string | null; fieldTs?: Record<string, number>; }

// 可承载富文本光标的块类型（图片 / 代码块 / 看板 / 分割线不参与纯文本行级光标逻辑）
const EDITABLE_TYPES = ['text', 'h1', 'h2', 'h3', 'quote', 'todo', 'bullet', 'numbered', 'toggle', 'callout'];

// === 全局状态与持久化 (LocalFirst + 远端同步由 useSync 统一托管) ===
// 初始为空数组：首启种子由 initSync 的「本地+远端都无数据」分支创建。
// 之前在这里预置一份种子页，会导致每次刷新第一帧先渲染种子文档、数据加载完再跳转
// ——表现为刷新时闪一下「NEXUS 协议指南」。置空后首帧无内容，加载完直接呈现正确页面。
const pages = ref<Page[]>([]);

// 初值取当前 hash：刷新时第一帧就瞄准要恢复的页，避免先渲染默认/种子页再跳转；
// 无 hash（首启）才回落 'default-page'（initSync 会建出该种子页）。
const activePageId = ref<string>(window.location.hash.slice(1) || 'default-page');
const activePage = computed(() => pages.value.find(p => p.id === activePageId.value));

// 启动加载态：数据(async initSync)载入、目标页(activePage)就绪前显示加载遮罩，
// 避免首帧空白/闪烁。目标页一就绪即撤下遮罩，直接呈现正确页面。
const booting = ref(true);
const showOverlay = ref(false);
watch(activePage, (ap) => { if (ap) { booting.value = false; showOverlay.value = false; } }, { immediate: true });
// 加载遮罩仅在明显偏慢(>150ms)时浮现：快速加载直接呈现页面，不闪一下遮罩反而更突兀
setTimeout(() => { if (booting.value) showOverlay.value = true; }, 150);
// 兜底：initSync 异常/极慢导致 activePage 长时间不就绪，超时也撤下，避免永久卡在加载态
setTimeout(() => { booting.value = false; showOverlay.value = false; }, 8000);

// 移动端视图状态：列表页(list) 与 内容页(content) 分离，像 Notion 一样走页面栈返回。
// 桌面端(md: 断点 ≥768px)仍是常驻侧边栏 + 主编辑区的分栏布局，此状态不参与。
const isMobile = ref(typeof window !== 'undefined' && window.innerWidth < 768);
const mobileView = ref<'list' | 'content'>('list');

// 移动端「阅读模式」：点开文档是阅读，不是编辑。
// 打开 / 切换文档后一律不落光标、不弹软键盘；只有用户真的点进某个 block 才解锁编辑。
// 这是状态门禁，不再依赖「进入后 N ms 内别聚焦」这类时序猜测：WebView / 输入法
// 无论什么时候把焦点塞回 contenteditable，都会被 onBlockFocus 拦下并交出焦点。
const readingMode = ref(false);
let suppressAutoFocusUntil = 0;

const enterContent = () => {
  if (!isMobile.value) return;
  if (mobileView.value !== 'content') mobileView.value = 'content';
  // 每次打开 / 切换一篇文档都重置阅读模式（含 hashchange、会话接力切页）。
  readingMode.value = true;
  suppressAutoFocusUntil = Date.now() + 900;
  setFocusConfig(null, null);
  const releaseFocus = () => {
    if (!readingMode.value) return;   // 用户已点进 block，绝不抢回焦点
    const ae = document.activeElement as HTMLElement | null;
    if (ae && (ae.isContentEditable || ae.tagName === 'INPUT' || ae.tagName === 'TEXTAREA')) ae.blur();
    window.getSelection()?.removeAllRanges();
    hideFormatToolbar();
  };
  nextTick(releaseFocus);
  // 内容页刚挂载时 WebView 可能晚一拍把焦点交回可编辑元素，补一次收尾；
  // 仍受 readingMode 守卫，用户已开始编辑时绝不执行。
  window.setTimeout(releaseFocus, 260);
};
// 关闭当前最上层的浮层（链接弹窗 / 设置 / 页面菜单 / 操作菜单 / 图标 / 封面 / 提及）。
// 返回是否关闭了某个浮层——用于「返回键先关浮层，再走页面栈/退出」，避免误退 App。
// 只收「真浮层」（有遮罩或独立弹层的那些）；格式工具栏 / 链接气泡属于随选区出现、
// 随选区消失的浮动件，状态可能残留，若让它们消费返回键，会导致返回键被永久吞掉。
/**
 * 浮层「闪现即关」的结构性防线（讯飞 / 百度输入法真机实测）。
 * 触屏上工具条按钮用 @pointerdown.prevent 打开浮层，工具条随即被 v-if 移除；
 * 浏览器在 touchend 之后补发的合成鼠标 / 指针事件会重新 hit-test，落到刚出现的
 * 遮罩上。部分 WebView / 输入法还会补发一次 pointerdown，于是旧的
 * 「pointerdown 授权 + click 关闭」也能被同一次短按凑齐，面板闪一下就没了
 * （长按不派发合成 click 反而正常）——这与具体是哪款输入法无关。
 *
 * 现在只认「真实触摸手势」，不猜事件延迟：
 * ① 遮罩关闭授权只能来自 touchstart —— 浏览器永远不会为合成事件补发 touch 事件；
 *    桌面形态则只认真实 mousedown（排除 sourceCapabilities.firesTouchEvents）。
 * ② 全局「点击外部关闭」只监听 pointerdown，且触屏浮层打开期间整体不参与关闭；
 * ③ 触屏忽略输入法附带派发的 Escape（手机没有物理 Esc 键，见 handleEscape）。
 */
let backdropArmedAt = 0;
// 面板内部动作的授权：合成 click 会重新 hit-test 到刚弹出的底部面板按钮上，
// 直接执行「转换区块为」等命令并把面板关掉，同样表现为「闪一下就没了」。
let overlayTouchArmedAt = 0;
let lastOverlayOpenAt = 0;
let overlayGestureSeq = 0;
let overlayGestureConsumedSeq = -1;
// 兜底上限：某些老 WebView 不派发 pointerdown，避免抑制状态永久不解除
const OVERLAY_OPEN_MAX_MS = 1500;
const markOverlayOpen = () => {
  lastOverlayOpenAt = Date.now();
  overlayGestureSeq += 1;
  backdropArmedAt = 0;      // 换浮层时清掉上一个遮罩残留的关闭授权
  overlayTouchArmedAt = 0;  // 新面板打开时不继承上一块面板的触摸授权
};
/** 次要防线：桌面 Esc / 返回键去抖用；主防线不依赖它。 */
const overlayInOpeningGesture = () =>
  overlayGestureSeq !== overlayGestureConsumedSeq &&
  Date.now() - lastOverlayOpenAt < OVERLAY_OPEN_MAX_MS;
/** 遮罩关闭授权：触屏只认真实 touchstart，桌面只认真实鼠标按下。
 *  合成 mousedown / pointerdown / click 都拿不到授权，因此同一次短按补发的
 *  事件序列无论被延迟多久，都关不掉刚打开的面板。 */
const armBackdrop = (e: Event) => {
  if (e.type === 'touchstart') {
    if (!(e as TouchEvent).changedTouches?.[0]) return;
    backdropArmedAt = Date.now();
    return;
  }
  if (isCoarsePointer.value) return;   // 触屏上的鼠标事件一律是兼容合成事件
  if ((e as any).sourceCapabilities?.firesTouchEvents) return;
  backdropArmedAt = Date.now();
};
/** 遮罩关闭统一入口：必须有真实按压授权才执行关闭。 */
const closeFromBackdrop = (close: () => void) => {
  if (Date.now() - backdropArmedAt > 1200) return;
  backdropArmedAt = 0;
  close();
};
/** 面板内动作同样只认真实触摸手势：面板自己收到过 touchstart 才放行其中的 click。
 *  打开浮层那一下的 touchstart 落在工具条按钮上，补发的合成 click 落进面板时
 *  没有授权，既不会误执行菜单命令，也不会连带把面板关掉。 */
const armOverlayTouch = () => { overlayTouchArmedAt = Date.now(); };
const guardOverlayClick = (e: MouseEvent) => {
  if (!isCoarsePointer.value) return;
  if (Date.now() - overlayTouchArmedAt > 1200) {
    e.preventDefault();
    e.stopPropagation();
  }
};

const closeTopmostOverlay = (): boolean => {
  // 新面板（+ / 块菜单 / 搜索 / Move to）是全屏或带遮罩的最上层，优先消费返回键
  if (anyMobileSheetOpen.value) { closeMobileSheets(); return true; }
  if (linkDialog.value.visible) { closeLinkDialog(); return true; }
  if (settingsOpen.value) { settingsOpen.value = false; return true; }
  if (pageMenuConfig.value.isOpen) { closePageMenu(); return true; }
  if (actionMenuConfig.value.isOpen) { actionMenuConfig.value.isOpen = false; return true; }
  if (iconPicker.value) { closeIconPicker(); return true; }
  if (coverAnchorEl.value) { closeCoverPicker(); return true; }
  if (coverRepositioning.value) { cancelCoverPosition(); return true; }
  if (coverActionsVisible.value) { coverActionsVisible.value = false; return true; }
  if (mentionTaskId.value) { closeMention(); return true; }
  return false;
};

// 从内容页返回列表（仅移动端）：左上返回箭头点击。
// 这是「显式返回」入口，必须永远可用，故**不**经过浮层判断——
// 否则某个残留的浮层状态会让箭头整个失效（用户就被困在文档里）。
const goToList = () => {
  if (!isMobile.value) return;
  (document.activeElement as HTMLElement | null)?.blur?.();
  mobileView.value = 'list';
};

// 会话接力：只有「冷启动且 URL 无 hash」时才允许远端状态恢复当前文档。
// 用户一旦自己选过页，或显式带 hash 打开，就永久放弃这次接力——避免另一台设备
// 的会话把本机正在看的屏幕抢走（接力 ≠ 实时强推）。
let sessionRestorePending = !window.location.hash.slice(1);
// 冷启动的「hash / 首篇兜底选页」完成前，接力状态先排队，否则会被兜底覆盖。
let sessionReady = false;
let pendingSession: SessionState | null = null;

// 切页统一出口：桌面端无副作用；移动端切到内容页（分离视图）。
const selectPage = (id: string) => {
  sessionRestorePending = false;
  activePageId.value = id;
  rememberRecentPage(id);   // 记录最近访问（Notion 的 Recent）
  reportSession({ activePageId: id });
  enterContent();
};

// 移动端形态切换（与 Tailwind md: 断点一致）：宽度 <768 视为移动端。
const updateIsMobile = () => { isMobile.value = window.innerWidth < 768; };

// === 侧边栏宽度：可拖拽调宽 + 记住（对齐 Notion，Notion 的侧边栏本就可拖拽）===
// 默认 240px（Notion 默认值），范围 180~480px（与 Notion 的可调区间一致）。
const SIDEBAR_W_KEY = 'nexus.sidebar.width';
const sidebarWidth = ref<number>((() => {
  try {
    const v = parseInt(localStorage.getItem(SIDEBAR_W_KEY) || '', 10);
    if (Number.isFinite(v) && v >= 180 && v <= 480) return v;
  } catch { /* localStorage 不可用则用默认 */ }
  return 240;
})());
const resizingSidebar = ref(false);
const startSidebarResize = (e: MouseEvent) => {
  e.preventDefault();
  const startX = e.clientX;
  const startW = sidebarWidth.value;
  resizingSidebar.value = true;
  const prevSelect = document.body.style.userSelect;
  document.body.style.userSelect = 'none'; // 拖拽时别选中文字
  const onMove = (ev: MouseEvent) => {
    sidebarWidth.value = Math.min(480, Math.max(180, startW + (ev.clientX - startX)));
  };
  const onUp = () => {
    window.removeEventListener('mousemove', onMove);
    window.removeEventListener('mouseup', onUp);
    document.body.style.userSelect = prevSelect;
    resizingSidebar.value = false;
    try { localStorage.setItem(SIDEBAR_W_KEY, String(Math.round(sidebarWidth.value))); } catch { /* 忽略 */ }
  };
  window.addEventListener('mousemove', onMove);
  window.addEventListener('mouseup', onUp);
};
// 安卓系统/手势返回（由 OnBackInvokedCallback / onBackPressed 驱动 window.__nexusBack）：
// 浮层打开时先收起浮层；否则内容页 → 回列表页；其余情况（列表页 / 桌面分栏形态）→ 退出 App。
//
// 【绝不能因 isMobile 为假就提前 return】只要注册了返回监听，原生就不再走系统默认的「finish
// activity」；此时若不调用 App.exitApp()，返回键会彻底失灵（表现为「点进文档后怎么按都退不出去」）。
// 所以退出是兜底分支，不是条件分支。
//
// 同一次「返回手势」可能被系统回调与下方应用内滑动手势同时触发，用 400ms 去抖避免重复执行
// （尤其避免 content→list 后被第二次触发而误退 App）。
let lastBackAt = 0;
const performBack = (allowExit: boolean): void => {
  // 少数输入法 / WebView 在焦点切换时会经原生层误派发一次返回回调，与浮层打开几乎
  // 同帧；真实用户按返回键不会这么快。不依赖手势令牌（补发的 pointerdown 会把它追平）。
  if (isCoarsePointer.value && lastOverlayOpenAt && Date.now() - lastOverlayOpenAt < 300) return;
  if (overlayInOpeningGesture() && Date.now() - lastOverlayOpenAt < 150) return;
  const now = Date.now();
  if (now - lastBackAt < 400) return;
  lastBackAt = now;
  if (closeTopmostOverlay()) return;
  if (isMobile.value && mobileView.value === 'content') {
    mobileView.value = 'list';
    return;
  }
  if (allowExit) App.exitApp();
};
const onBackButton = () => performBack(true);

// 应用内「从左边缘右滑返回」手势：弥补部分 ROM / Android 12 系统手势不生效的情况，
// 也让用户在任何界面都能用触屏滑动返回（设置页关浮层、文档内容页回列表）。
// 仅识别「左边缘起手 + 向右滑 + 水平主导 + 短时」的滑动；阅读下滑、封面拖拽等不拦截。
let swipeStartX = 0;
let swipeStartY = 0;
let swipeStartT = 0;
let swipeFromEdge = false;
const SWIPE_EDGE = 36;      // 起手距左边缘阈值(px)
const SWIPE_MIN_DX = 56;    // 最小水平位移(px)
const SWIPE_MAX_DY = 90;    // 最大垂直偏移(px)
const SWIPE_MAX_T = 600;    // 最大时长(ms)
const onSwipeBackStart = (e: TouchEvent): void => {
  if (!isMobile.value) return;
  const t = e.touches[0];
  if (!t) return;
  swipeStartX = t.clientX;
  swipeStartY = t.clientY;
  swipeStartT = Date.now();
  swipeFromEdge = t.clientX <= SWIPE_EDGE;
};
const onSwipeBackEnd = (e: TouchEvent): void => {
  if (!isMobile.value || !swipeFromEdge) { swipeFromEdge = false; return; }
  swipeFromEdge = false;
  const t = e.changedTouches[0];
  if (!t) return;
  const dx = t.clientX - swipeStartX;
  const dy = t.clientY - swipeStartY;
  const dt = Date.now() - swipeStartT;
  if (dx >= SWIPE_MIN_DX && Math.abs(dy) <= SWIPE_MAX_DY && dt <= SWIPE_MAX_T) {
    // 滑动手势不应退 App（避免误触直接退出），仅做「关浮层 / 回列表」。
    performBack(false);
  }
};


// === 移动端：输入法弹起时，滑动文档自动收起输入法 ===
// 安卓常见交互：键盘占了半屏，此时再滑动文档的意图多半是「去看内容 / 让出屏幕」，应自动收起，
// 不必先按一次返回。仅在「确有可编辑焦点」且「未在做跨块文本拖选」时触发，避免抢掉选区。
const KB_DISMISS_DRAG = 64;   // 判定为「滑动」的最小位移(px)
let kbDragStartY = 0;
let kbDragTracking = false;
const getActiveEditable = (): HTMLElement | null => {
  const ae = document.activeElement as HTMLElement | null;
  if (!ae) return null;
  return (ae.isContentEditable || ae.tagName === 'INPUT' || ae.tagName === 'TEXTAREA') ? ae : null;
};
// 长按块 → 自有块菜单（Notion 的 Duplicate / Move to / Turn into / Delete）。
// Android WebView 长按通常会派发 contextmenu（onEditorContextMenu 处理）；这里再加一条
// 计时器兜底，覆盖部分 ROM / 输入法不派发 contextmenu 的情况。两道守卫避免抢走系统选词：
// ① 触摸位移超过 10px 判为滚动；② 若期间系统已建立非空选区或刚派发 selectionchange，让位。
let lastSelectionChangeAt = 0;
let blockLongPressTimer = 0;
let blockLongPressId = '';
let blockLongPressX = 0;
let blockLongPressY = 0;
const cancelBlockLongPress = () => {
  if (blockLongPressTimer) { window.clearTimeout(blockLongPressTimer); blockLongPressTimer = 0; }
  blockLongPressId = '';
};
const armBlockLongPress = (blockId: string, x: number, y: number) => {
  cancelBlockLongPress();
  if (!isCoarsePointer.value || !blockId) return;
  blockLongPressId = blockId;
  blockLongPressX = x;
  blockLongPressY = y;
  blockLongPressTimer = window.setTimeout(() => {
    blockLongPressTimer = 0;
    if (!blockLongPressId) return;
    const sel = window.getSelection();
    if ((sel && !sel.isCollapsed) || Date.now() - lastSelectionChangeAt < 400) {
      cancelBlockLongPress();
      return;
    }
    const id = blockLongPressId;
    cancelBlockLongPress();
    openBlockMenu(id);
  }, 520);
};

const onEditorTouchStart = (e: TouchEvent) => {
  if (!isMobile.value || mobileView.value !== 'content') return;
  const t = e.touches[0];
  kbDragStartY = t ? t.clientY : 0;
  // 仅当触摸落在「非可编辑区」（块间空白 / 侧边 / 标题外）时才允许「滑动收键盘」。
  // 块内滑动一律不收键盘——否则「软键盘弹起→在块内上滑查看被遮挡内容」会与收键盘冲突，
  // 表现为键盘反复弹收、输入被掐断（用户反馈的矛盾场景）。
  const targetEl = t ? (t.target as HTMLElement) : null;
  const onEditable = !!(targetEl && (targetEl.closest('.ce-block') || targetEl.closest('input, textarea')));
  kbDragTracking = !onEditable;
  if (onEditable && targetEl) {
    const row = targetEl.closest('[data-block-id]') as HTMLElement | null;
    armBlockLongPress(row?.dataset.blockId || '', t?.clientX ?? 0, t?.clientY ?? 0);
  } else {
    cancelBlockLongPress();
  }
};
const onEditorTouchMove = (e: TouchEvent) => {
  const mt = e.touches[0];
  if (blockLongPressId && blockLongPressTimer && mt &&
      (Math.abs(mt.clientX - blockLongPressX) > 10 || Math.abs(mt.clientY - blockLongPressY) > 10)) {
    cancelBlockLongPress();
  }
  if (!kbDragTracking) return;
  const t = e.touches[0];
  if (!t) return;
  // 先做廉价的位移判断：滚动过程中本函数每帧都会被调用，未达阈值前
  // 绝不触碰 Selection / activeElement（两者都会触发同步布局，拖慢滚动）。
  if (Math.abs(t.clientY - kbDragStartY) < KB_DISMISS_DRAG) return;
  // 已经拖出选区：让位给选区引擎，不抢
  if (hasTextSelection()) { kbDragTracking = false; return; }
  const ae = getActiveEditable();
  if (!ae) { kbDragTracking = false; return; }
  // 上/下滑都算「有意图的滑动」（对应「往下翻看更多」与「下滑收起」两种表述）
  kbDragTracking = false;
  ae.blur();
};
const onEditorTouchEnd = () => { kbDragTracking = false; cancelBlockLongPress(); };

// 受控下拉刷新（仅移动端）：
// - 列表页才允许下拉刷新；内容编辑页整体禁用（与安卓手势导航不再冲突）。
// - 列表滚动位置实时上报，仅顶部可触发，避免阅读时下滑误刷新。
const listScrollRef = ref<HTMLElement | null>(null);
let listScrollRaf = 0;
const onListScroll = (e: Event) => {
  if (!isMobile.value) return;
  const el = e.target as HTMLElement;
  const atTop = el.scrollTop <= 0;
  if (listScrollRaf) return;
  listScrollRaf = requestAnimationFrame(() => {
    listScrollRaf = 0;
    setNativeListAtTop(atTop);
  });
};
// 受控下拉刷新：仅「移动端 + 列表页 + 无浮层」时允许。浮层（设置 / 菜单 / 导入向导等）
// 自带滚动，下拉应是滚动其内容而非触发全局刷新——尤其设置界面，下滑应滚设置而非刷新。
// overlayOpen 在下方定义，故 mobileView 的 watch 不取 immediate（避免 const 暂时性死区），
// 初值在 onMounted 中基于 overlayOpen 设置；overlayOpen 的变化在下方单独 watch。
const syncPullRefresh = () => {
  if (!isMobile.value) return;
  setNativePullRefresh(mobileView.value === 'list' && !overlayOpen.value);
  const el = listScrollRef.value;
  setNativeListAtTop(!el || el.scrollTop <= 0);
};
watch(mobileView, syncPullRefresh);

// === 全局搜索 ===
// 匹配范围：页面标题 + 所有块的正文（转纯文本后匹配）。
// 命中正文时给出上下文片段，并用 <mark> 高亮关键词。
const searchQuery = ref('');
const plainText = (html: string) => html.replace(/<[^>]+>/g, ' ').replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>').replace(/\s+/g, ' ').trim();

interface SearchHit { page: Page; snippet: string; isTitleHit: boolean }
const searchResults = computed<SearchHit[]>(() => {
  const q = searchQuery.value.trim().toLowerCase();
  if (!q) return [];
  const hits: SearchHit[] = [];
  for (const page of pages.value) {
    const title = page.title || '无标题';
    if (title.toLowerCase().includes(q)) {
      // 标题命中也要高亮，否则用户看不出这条为何被匹配
      const idx = title.toLowerCase().indexOf(q);
      hits.push({
        page,
        isTitleHit: true,
        snippet: `${escapeHtml(title.slice(0, idx))}<mark style="background-color:rgb(var(--warn));color:rgb(var(--onaccent));padding:0 1px;border-radius:2px;">${escapeHtml(title.slice(idx, idx + q.length))}</mark>${escapeHtml(title.slice(idx + q.length))}`,
      });
      continue;
    }
    // 标题未命中则找正文首个匹配块，取关键词前后各 30 字作为上下文
    for (const t of page.tasks ?? []) {
      if (t.deletedAt) continue;
      const text = plainText(t.content || '');
      const idx = text.toLowerCase().indexOf(q);
      if (idx === -1) continue;
      const from = Math.max(0, idx - 30);
      const to = Math.min(text.length, idx + q.length + 30);
      const before = escapeHtml(text.slice(from, idx));
      const hit = escapeHtml(text.slice(idx, idx + q.length));
      const after = escapeHtml(text.slice(idx + q.length, to));
      hits.push({
        page,
        isTitleHit: false,
        snippet: `${from > 0 ? '…' : ''}${before}<mark style="background-color:rgb(var(--warn));color:rgb(var(--onaccent));padding:0 1px;border-radius:2px;">${hit}</mark>${after}${to < text.length ? '…' : ''}`,
      });
      break; // 每个页面只取第一个匹配块，避免结果冗长
    }
  }
  return hits.slice(0, 30); // 上限避免侧边栏过长
});

// Ctrl+Shift+F 唤起搜索（与主流编辑器一致）
const handleSearchHotkey = (e: KeyboardEvent) => {
  if ((e.ctrlKey || e.metaKey) && e.shiftKey && e.key.toLowerCase() === 'f') {
    e.preventDefault();
    // 移动端内容页看不到侧栏搜索框，改用全屏搜索面板（含最近访问 / 收藏）
    if (isMobile.value && mobileView.value === 'content') { openSearchSheet(); return; }
    const input = document.querySelector('input[placeholder*="搜索标题"]') as HTMLInputElement | null;
    input?.focus();
    input?.select();
  }
};

// 标题层级：用于「可折叠标题」（Notion 的 toggle heading）
const HEADING_LEVEL: Record<string, number> = { h1: 1, h2: 2, h3: 3 };
const isCollapsible = (task: Task) => task.type === 'toggle' || !!HEADING_LEVEL[task.type];

// 左槽内除悬浮手柄外还会渲染「块类型标记」的块。移动端槽位为流内排布，
// 必须按此分档留足宽度（手柄 36 + gap 4 + 标记 20 + pr-1 4 = 64px），
// 否则标记会溢出到右侧 flex-1 正文区，表现为蓝点/序号压在文字上。
// 复选框与折叠三角/圆点/序号/标注图标全部入槽、共用同一列。
const hasBlockMarker = (task: Task) =>
  task.type === 'todo' || task.type === 'bullet' || task.type === 'numbered' ||
  isCollapsible(task) || task.type === 'callout';

// === 折叠引擎 ===
// toggle：隐藏其后所有层级更深的块，直到遇到同级或更浅的块
// 标题：忽略缩进，隐藏其后所有内容，直到遇到同级或更高级的标题
const hiddenTaskIds = computed(() => {
  const hidden = new Set<string>();
  const list = activePage.value?.tasks ?? [];
  let active: { ignoreLevel: boolean; level: number; isEnd: (t: Task) => boolean } | null = null;
  for (const t of list) {
    const level = t.indentLevel || 0;
    if (active) {
      const within = active.ignoreLevel || level > active.level;
      if (within && !active.isEnd(t)) { hidden.add(t.id); continue; }
      active = null;
    }
    if (!t.payload?.collapsed) continue;
    if (t.type === 'toggle') {
      active = { ignoreLevel: false, level, isEnd: () => false };
    } else if (HEADING_LEVEL[t.type]) {
      const lv: number = HEADING_LEVEL[t.type];
      active = { ignoreLevel: true, level, isEnd: (x: Task): boolean => { const hl = HEADING_LEVEL[x.type]; return !!hl && hl <= lv; } };
    }
  }
  return hidden;
});
const visibleTasks = computed(() => (activePage.value?.tasks ?? []).filter((t: Task) => !t.deletedAt && !hiddenTaskIds.value.has(t.id)));

// P1 补充：块的「结构性变化」（增 / 删 / 拖拽重排 / 合并 / 拆分）都是直接改 tasks 数组
// （splice 或整体重赋值），不经过 updateTask，因此不触发即时保存——过去只靠 4s 对账兜底，
// 于是「删了空行/块，几秒内刷新」删除就丢了、空行回来（用户反馈的 bug）。
// 这里监听 tasks 的 id 序列签名：结构一变立即 markDirty。内容编辑仍走 updateTask（id 序列不变、不重复触发），
// 二者合一即覆盖全部改动路径，4s 对账退居纯安全网。
watch(
  () => activePage.value?.tasks.map((t: Task) => t.id).join(','),
  () => { if (activePage.value) markDirty(activePage.value.id); }
);

// === P2 全虚拟滚动（变高） ===
// 长文档即使首屏渐进，最终全部挂载也会让滚动/内存吃紧。P2 只渲染「视口 ± overscan」的块，上下用 spacer 占位。
// 块高先按类型估算，挂载后实测校正；ResizeObserver 跟踪内容/图片导致的块高变化，并对「视口上方块的尺寸变化」
// 补偿 scrollTop，避免滚动跳动。offsets 用「版本号缓存」：只有列表或某块高度变化才重算前缀和，滚动时 O(1) 命中。
// 关键不变量：焦点块不能被卸载；键盘/跳转/搜索先把目标块滚进视口（纳入窗口并挂载）再聚焦（见 focusConfig watch）。
// 开关 virtualScrolling=false → 退回 P3「渐进全挂载」，便于对照与回退。
// 关闭虚拟滚动，改为「整篇挂载」（渐进式，见 renderedTasks / scheduleRenderGrowth）。
// 原因：虚拟滚动靠「估算未挂载块的高度」撑总高度，估算永远做不到精确（字体、图片、换行都会让它偏），
// 偏了就表现为——滚不到真正的底部、拖到底疯狂跳、静止时抖动。为了修这些我们已经打了多层补丁
// （锚点补偿 / 冻结模型 / 关原生锚定 / 收敛检测），代价高却仍不稳定。
// 用户明确偏好「稳定可靠 > 速度」，且实测 Notion 长文档也是「先空白卡一下、之后长度精确、永远能触底」，
// 那正是整篇挂载的形态。故改回整篇挂载：总高度 = 真实 DOM 高度，天然精确，不存在估算误差。
const virtualScrolling = ref(false);
const VIRTUAL_OVERSCAN = 2;                 // 视口上下各多渲染 2 屏（1 屏在快速滚动时会一帧跳过，出现空白闪现）
const VIRTUAL_QUANT = 24;                   // 窗口按 N 块一档对齐，避免拖动滚动条时每帧都重渲染
const scrollEl = ref<HTMLElement | null>(null);
const blockHeights = ref<Record<string, number>>({});
// 图片自然尺寸（按 asset 引用聚合，同一张图复用）。用于：①虚拟滚动的「估算高度」用真实宽高比，
// 而非固定 520 → 滚动条总行程更接近真实值，解决「拖不到底」；②渲染时按宽高比预留占位，
// 图片异步加载完成不再撑高重排（修 80% 处行抖动）。尺寸在「首次解析/加载」时写入，之后一直准确。
const imageDims = reactive<Record<string, { w: number; h: number }>>({});
const vStart = ref(0);
const vEnd = ref(0);
const vTop = ref(0);
const vBottom = ref(0);
// 「量高过程」标记：打开长文档时先把全篇逐块量一遍真实高度（见 startMeasurePass），
// 期间窗口由量高逻辑直接控制，禁止滚动/RO 改窗口。量完后所有块高度都是实测值，总高度固定。
const measureAll = ref(false);
// 「滚动补偿冻结」：量高完成后置 true，此后**不再为了补偿而写 scrollTop**。
// 这是修「不动滚轮时内容与滚动条一起上下抖」的关键：
// 写 scrollTop → 触发 scroll 事件 → 重算窗口 → 新块挂载 → 测高 → 又写 scrollTop，
// 会形成自激振荡。量完之后高度模型已完整，再挪滚动位置没有收益，只会抖。
// 用户明确偏好「稳定可靠 > 速度」，故此处宁可偶尔有一次内容位移，也不要持续抖动。
const heightsFrozen = ref(false);
// 已量过的页：量过的页再打开直接复用（秒开且稳）；resize（宽度变 → 文字重排）或字体就绪后清空重来。
// 注意不能只靠「blockHeights 里有没有值」判断要不要量——高度是跨页持久的，
// 若某页是在字体/图片就绪前量的，那份偏小的高度会一直被沿用，导致总高度被低估 → 滚不到底。
const measuredPageIds = new Set<string>();
// 收敛检测：RO 还在改高度就说明模型没稳定（字体刚生效、图片刚撑开），此时不能冻结。
let roActivity = false;
let settleFrames = 0;
let listVersion = 0;
let heightsVersion = 0;

// 估算高度缓存：只有「剥离标签后的文本长度」需要跑正则，故按 (content 引用, type, 缩进) 缓存。
// 每次重算 offsets 都要遍历全篇（1418 块），没缓存就等于每次都对全篇做一遍正则剥离。
const estCache = new Map<string, { raw: string; ty: string; lv: number; h: number }>();
const estimateBlockHeight = (t: Task): number => {
  const raw = t.content || '';
  const lv = t.indentLevel || 0;
  const cached = estCache.get(t.id);
  if (cached && cached.raw === raw && cached.ty === t.type && cached.lv === lv) return cached.h;
  let h = 0;
  switch (t.type) {
    case 'divider': h = 33; break;
    case 'image': {
      // 有真实尺寸时按「内容列宽 × 宽高比」估算（竖版大图不再被估成 520 而严重偏短）；否则回落到 520。
      const ref = t.payload?.url as string | undefined;
      const d = (t.payload?.width && t.payload?.height)
        ? { w: t.payload.width, h: t.payload.height }
        : (ref ? imageDims[ref] : null);
      if (d && d.w > 0) { const CW = 760; const dw = Math.min(d.w, CW); h = Math.round(dw * d.h / d.w) + 10; }
      else h = 520;
      break;
    }
    case 'todo': h = 40; break;
    case 'h1': h = 52; break;
    case 'h2': h = 44; break;
    case 'h3': h = 38; break;
    case 'callout': h = 72; break;
    default: {
      const len = raw.replace(/<[^>]*>/g, '').length;
      h = 24 + Math.max(0, Math.ceil(len / 60) - 1) * 26;
    }
  }
  if (estCache.size > 8000) estCache.clear();
  estCache.set(t.id, { raw, ty: t.type, lv, h });
  return h;
};
const heightOf = (t: Task): number => blockHeights.value[t.id] || estimateBlockHeight(t);

// 前缀和 offsets（offsets[i]=前 i 块高度和），按 (listVersion, heightsVersion) 缓存
let offsetsCache: { lv: number; hv: number; arr: number[] } | null = null;
const buildOffsets = (): number[] => {
  const lv = listVersion, hv = heightsVersion;
  if (offsetsCache && offsetsCache.lv === lv && offsetsCache.hv === hv) return offsetsCache.arr;
  const all = visibleTasks.value;
  const arr = new Array<number>(all.length + 1);
  arr[0] = 0;
  for (let i = 0; i < all.length; i++) arr[i + 1] = arr[i] + heightOf(all[i]);
  offsetsCache = { lv, hv, arr };
  return arr;
};

// 滚动方向：上滑时「上方」要多备货——空白闪现几乎都发生在上滑
// （下滑时内容往下长，视觉上不缺东西；上滑时上方块还没挂载就是实打实的空白）。
let lastScrollTop = 0;
let scrollDirUp = false;
const onEditorScrollDir = (el: HTMLElement) => {
  const t = el.scrollTop;
  if (t < lastScrollTop - 2) scrollDirUp = true;
  else if (t > lastScrollTop + 2) scrollDirUp = false;
  lastScrollTop = t;
};

const recomputeRange = () => {
  if (!virtualScrolling.value) return;
  if (measureAll.value) return; // 量高中：窗口由 stepMeasure 直接控制，别被滚动/RO 打断
  const all = visibleTasks.value;
  const el = scrollEl.value;
  if (!el || all.length === 0) {
    if (vStart.value !== 0 || vEnd.value !== all.length) { vStart.value = 0; vEnd.value = all.length; vTop.value = 0; vBottom.value = 0; }
    return;
  }
  const offsets = buildOffsets();
  const total = offsets[all.length];
  const top = el.scrollTop;
  const bottom = top + el.clientHeight;
  const over = el.clientHeight * VIRTUAL_OVERSCAN;
  const overTop = scrollDirUp ? over * 2 : over;   // 上滑：上方多备一屏
  // 第一个 bottom > top-overTop 的块
  let lo = 0, hi = all.length;
  while (lo < hi) { const mid = (lo + hi) >> 1; if (offsets[mid + 1] > top - overTop) hi = mid; else lo = mid + 1; }
  const rawStart = lo;
  // 第一个 top >= bottom+over 的块
  lo = rawStart; hi = all.length;
  while (lo < hi) { const mid = (lo + hi) >> 1; if (offsets[mid] < bottom + over) lo = mid + 1; else hi = mid; }
  const rawEnd = lo;
  // 窗口按 QUANT 个块一档对齐：拖动滚动条时窗口不会每帧都变，
  // 重渲染频率从「每帧一次」降到「每跨越一档一次」，这是滚动丝滑度的关键。
  const start = Math.max(0, Math.floor(rawStart / VIRTUAL_QUANT) * VIRTUAL_QUANT);
  const end = Math.min(all.length, Math.max(Math.ceil(rawEnd / VIRTUAL_QUANT) * VIRTUAL_QUANT, start + VIRTUAL_QUANT));
  const t = offsets[start];
  const b = Math.max(0, total - offsets[end]);
  if (start !== vStart.value || end !== vEnd.value || t !== vTop.value || b !== vBottom.value) {
    vStart.value = start; vEnd.value = end; vTop.value = t; vBottom.value = b;
  }
};

// === Notion 式「先量全篇、后固定滚轮」===
// 之前只有「视口内的块」是实测高度，视口外的全靠估算 → 滚动时估算不断被实测替换，
// 总高度一直变 → 滚轮长度漂移、拖到哪内容就跟着抖（后半段尤其明显）。
// 这里在打开长文档时用一个「滑动测量窗口」把全篇逐块量一遍：每帧挂载一档，量完滑走，
// DOM 常驻数量恒定（不会一次挂载整篇），测得的真实高度留在 blockHeights 里永久生效。
// 量完之后：总高度 = 全篇实测之和，不再变化 → 右侧滚轮长度固定，拖到哪就加载到哪；
// 而渲染仍然只画视口那一档（窗口机制保留，滚动照样快）。
const MEASURE_CHUNK = 200; // 每帧挂载的块数：够大则量得快，够小则单帧不卡死
let measurePos = 0;
let measureWait = 0;
let measureRaf: number | null = null;
const finishMeasure = () => {
  measureRaf = null;
  // 等最后一批 ResizeObserver 把实测高度收上来，再切回正常窗口
  requestAnimationFrame(() => requestAnimationFrame(() => {
    measureAll.value = false;
    heightsFrozen.value = true; // 量完 → 冻结滚动补偿，此后不再因尺寸变化挪动滚动位置
    measuredPageIds.add(activePageId.value); // 本页已量过：再打开直接复用
    recomputeRange();
  }));
};
const stepMeasure = () => {
  const all = visibleTasks.value;
  if (all.length === 0) { finishMeasure(); return; }
  if (measurePos < all.length) {
    const end = Math.min(measurePos + MEASURE_CHUNK, all.length);
    const offsets = buildOffsets();
    vStart.value = measurePos;
    vEnd.value = end;
    vTop.value = offsets[measurePos];
    vBottom.value = Math.max(0, offsets[all.length] - offsets[end]);
    measurePos = end;
    measureRaf = requestAnimationFrame(stepMeasure);
    return;
  }
  // 全篇已挂载过：先等图片宽高比回填，再等高度模型「收敛」，最后才冻结。
  // ①等图片：图片块此刻还没占位会被量成矮块，之后加载又撑高 → 总高度再变，等于白量（最多约 1 秒）。
  const pending = all.some((t) => t.type === 'image' && isAssetRef(t.payload?.url) && !imageDims[t.payload!.url as string]);
  if (pending && measureWait < 60) { measureWait++; measureRaf = requestAnimationFrame(stepMeasure); return; }
  // ②等收敛：RO 还在改高度说明字体刚生效 / 图片刚撑开，模型没稳。
  //   此时冻结会把「偏小的高度」固化下来 → 总高度被低估 → 表现为滚轮滚不到底、拖到底疯狂跳。
  //   连续 3 帧没有高度变化才认为稳了（总帧数设上限，避免死等）。
  if (roActivity) {
    roActivity = false;
    settleFrames = 0;
    if (measureWait < 180) { measureWait++; measureRaf = requestAnimationFrame(stepMeasure); return; }
  }
  if (settleFrames < 3) { settleFrames++; measureRaf = requestAnimationFrame(stepMeasure); return; }
  finishMeasure();
};
const startMeasurePass = () => {
  if (!virtualScrolling.value) { heightsFrozen.value = true; return; } // 整篇挂载模式没有 spacer，无需量高
  if (measureRaf != null) { cancelAnimationFrame(measureRaf); measureRaf = null; }
  const all = visibleTasks.value;
  if (all.length === 0) { measureAll.value = false; heightsFrozen.value = true; recomputeRange(); return; }
  measureAll.value = true;
  heightsFrozen.value = false; // 量高期间允许测高（此时高度模型还没定型）
  // 丢掉本页旧的实测高度：上一轮可能是在字体/图片就绪前量的，那份偏小的高度必须作废，
  // 否则重新量也只是在旧值上「看着没变化」，错误模型照样被冻结沿用。
  for (const t of all) delete blockHeights.value[t.id];
  measurePos = 0;
  measureWait = 0;
  settleFrames = 0;
  roActivity = false;
  measureRaf = requestAnimationFrame(stepMeasure);
};

// 窗口尺寸变化 → 文字重排、块高全变，之前量好的高度模型失效：解冻并重跑一遍量高。
// 防抖 200ms，避免拖拽窗口时反复触发。
// 响应式视口高度：封面按 30vh 对齐 Notion，窗口缩放 / 横竖屏切换要即时跟随
const viewportH = ref(typeof window !== 'undefined' ? window.innerHeight : 900);
let resizeTimer: ReturnType<typeof setTimeout> | null = null;
const onWindowResize = () => {
  viewportH.value = window.innerHeight;
  if (resizeTimer) clearTimeout(resizeTimer);
  resizeTimer = setTimeout(() => {
    measuredPageIds.clear(); // 宽度变了 → 文字重排，所有页的高度都要重量
    heightsFrozen.value = false;
    startMeasurePass();
  }, 200);
};
window.addEventListener('resize', onWindowResize);
onUnmounted(() => {
  window.removeEventListener('resize', onWindowResize);
  if (resizeTimer) clearTimeout(resizeTimer);
});

// 字体就绪会改变文字度量：若首轮量高发生在字体生效之前，量到的是回退字体的高度（通常偏小），
// 冻结后总高度被低估 → 滚轮滚不到底。字体就绪后作废重来一次（只补一次）。
const onFontsReady = () => {
  if (measuredPageIds.size === 0) return; // 还没量过，正常流程会用就绪后的字体量，无需补
  measuredPageIds.clear();
  heightsFrozen.value = false;
  startMeasurePass();
};
try {
  const f = (document as any).fonts;
  if (f && f.ready && typeof f.ready.then === 'function') f.ready.then(() => onFontsReady()).catch(() => {});
} catch { /* 不支持 FontFaceSet 的浏览器忽略 */ }

// <main> 滚动容器 ref：挂载即算一次窗口（切页时 <main> 重挂载、scrollTop 归零）
const onMainRef = (el: any) => { scrollEl.value = (el as HTMLElement) || null; if (el) recomputeRange(); };
// 把某块滚进视口中上部（键盘/跳转/搜索用）；会把它纳入渲染窗口并挂载
const scrollTaskIntoView = (id: string) => {
  const all = visibleTasks.value;
  const idx = all.findIndex((t) => t.id === id);
  const el = scrollEl.value;
  if (idx < 0 || !el) return;
  const offsets = buildOffsets();
  const blockTop = offsets[idx];
  const blockH = heightOf(all[idx]);
  const viewH = el.clientHeight;
  let target = blockTop - Math.min(80, viewH * 0.2);
  if (blockH > viewH) target = blockTop - 16;
  const maxTop = Math.max(0, offsets[all.length] - viewH);
  el.scrollTop = Math.max(0, Math.min(target, maxTop));
  recomputeRange();
};

// 观测当前挂载块：记录真实高度（量高阶段用），并把一批变化合并为一次 heightsVersion 自增 + 一次 recompute。
//
// 重要：这里**不再写 scrollTop**。此前为了「补偿」而写 scrollTop，与另一条链路闭环成自激振荡：
//   写 scrollTop → 触发 scroll 事件 → 重算窗口 → 新块挂载 → 测高 → 高度变了 → 又写 scrollTop → …
// 表现就是「不动滚轮时，内容和滚动条持续一起上下抖」。
// 用户明确偏好稳定可靠 > 速度：宁可偶尔有一次内容位移，也不要无休止抖动。
// 量高完成后（heightsFrozen）连高度更新也停掉：此时高度模型已完整，再接受 RO 更新只会让
// offsets / 总高度反复微调 → 滚动条长度继续抖。需要重新适应时（切页 / 改窗口 / 结构性增删）再解冻。
const blockRO = new ResizeObserver((entries) => {
  if (heightsFrozen.value) return; // 已量完：高度模型冻结，不再因为观测而改动任何东西
  if (!scrollEl.value) return;
  let changed = false;
  for (const en of entries) {
    const node = en.target as HTMLElement;
    const id = node.getAttribute('data-block-id');
    if (!id) continue;
    const h = node.offsetHeight;
    if (h <= 0) continue;
    if (blockHeights.value[id] === h) continue;
    blockHeights.value[id] = h;
    changed = true;
  }
  if (!changed) return;
  roActivity = true; // 标记「模型还在变」，量高收尾要等它停下来才冻结
  heightsVersion++; // 整批一次，避免多次 O(n) 前缀和重建
  recomputeRange();
});
const observedIds = new Set<string>();
const observeBlocks = () => {
  nextTick(() => {
    const el = scrollEl.value;
    if (!el) return;
    // 只观测新出现的块。此前每次窗口变化都 disconnect + 全量重观测，
    // 拖动滚动条时每帧一遍 O(n)，是长文档滚动掉帧的主力之一。
    const nodes = el.querySelectorAll('[data-block-id]');
    const current = new Set<string>();
    for (const n of nodes) {
      const id = n.getAttribute('data-block-id');
      if (!id) continue;
      current.add(id);
      if (!observedIds.has(id)) { observedIds.add(id); blockRO.observe(n); }
    }
    for (const id of observedIds) if (!current.has(id)) observedIds.delete(id);
  });
};

const windowedTasks = computed(() => virtualScrolling.value ? visibleTasks.value.slice(vStart.value, vEnd.value) : visibleTasks.value);
watch(windowedTasks, () => observeBlocks(), { flush: 'post' });
// 列表/高度版本变化 → 让 offsets 缓存失效并重算窗口
watch(visibleTasks, (cur, prev) => {
  listVersion++;
  // 结构性增删（新建/删除块）：解冻高度模型，让新块能被量到。
  // 纯打字不改变块数，保持冻结 —— 否则每敲一个字都可能触发一轮「测高 → 偏移变 → 窗口动」的抖动。
  if (!prev || cur.length !== prev.length) heightsFrozen.value = false;
  nextTick(() => recomputeRange());
});
// 切页：<main> 重挂载、scrollTop 归零，从顶部重建窗口。
// 若本页还有没量过真实高度的块，先跑一遍「量全篇」，把总高度固定下来（滚轮长度不再变）；
// 已经全量过的页（回头再看）直接建窗口，秒开且不抖动。
watch(activePageId, () => {
  listVersion++;
  nextTick(() => {
    // 本页量过就直接复用（秒开且稳）；没量过才跑量高。
    // 不用「blockHeights 有没有值」判断：高度跨页持久，字体就绪前量出来的偏小值会一直被复用。
    if (measuredPageIds.has(activePageId.value)) { heightsFrozen.value = true; recomputeRange(); }
    else startMeasurePass();
  });
});

// === P3 渐进全挂载（virtualScrolling=false 时的回退形态）===
const INITIAL_RENDER = 80;
const RENDER_CHUNK = 80;
const renderCount = ref(INITIAL_RENDER);
const renderedTasks = computed(() => {
  const all = visibleTasks.value;
  return all.length <= renderCount.value ? all : all.slice(0, renderCount.value);
});
let renderIdleHandle: number | null = null;
const scheduleRenderGrowth = () => {
  if (virtualScrolling.value) return;
  if (renderIdleHandle != null) return;
  const step = () => {
    renderIdleHandle = null;
    const total = visibleTasks.value.length;
    if (renderCount.value >= total) return;
    renderCount.value = Math.min(renderCount.value + RENDER_CHUNK, total);
    scheduleRenderGrowth();
  };
  const ric = (window as any).requestIdleCallback as undefined | ((cb: () => void, o?: { timeout: number }) => number);
  renderIdleHandle = ric ? ric(step, { timeout: 1000 }) : (window.setTimeout(step, 150) as unknown as number);
};
watch(activePageId, () => { renderCount.value = INITIAL_RENDER; }, { immediate: true });
watch(() => !virtualScrolling.value && renderCount.value < visibleTasks.value.length, (need) => { if (need) scheduleRenderGrowth(); }, { immediate: true });

// 最终渲染列表 + 是否显示 spacer
const displayTasks = computed(() => virtualScrolling.value ? windowedTasks.value : renderedTasks.value);
const showSpacers = computed(() => virtualScrolling.value && visibleTasks.value.length > 0);

// 滚动：虚拟模式重算窗口；回退模式按需补挂
// 滚动事件一帧可能触发多次，重算窗口合并到下一帧即可（反正读的是当时的 scrollTop）
let recomputeRaf: number | null = null;
const scheduleRecompute = () => {
  if (recomputeRaf != null) return;
  recomputeRaf = requestAnimationFrame(() => { recomputeRaf = null; recomputeRange(); });
};

const onEditorScroll = (e: Event) => {
  hideFormatToolbar();
  closeCoverPicker();
  if (virtualScrolling.value) {
    const el = e.currentTarget as HTMLElement | null;
    if (el) onEditorScrollDir(el);
    scheduleRecompute();
    return;
  }
  const el = e.currentTarget as HTMLElement | null;
  if (el && el.scrollTop + el.clientHeight >= el.scrollHeight - 600 && renderCount.value < visibleTasks.value.length) {
    renderCount.value = Math.min(renderCount.value + RENDER_CHUNK, visibleTasks.value.length);
  }
};
// 渲染索引 ≠ 数据索引（折叠会跳过块），键盘逻辑必须使用数据索引
const realIndexMap = computed(() => {
  const map = new Map<string, number>();
  // 用 visibleTasks（已剔除折叠与墓碑块），与键盘/光标逻辑看到的数据索引一致
  visibleTasks.value.forEach((t: Task, i: number) => map.set(t.id, i));
  return map;
});
const realIndexOf = (task: Task) => realIndexMap.value.get(task.id) ?? 0;

// 编号列表序号：只累计「同级且相邻」的 numbered 块，遇到其它类型或更浅层级则重置
const getNumberedIndex = (task: Task) => {
  const list = (activePage.value?.tasks ?? []).filter((t: Task) => !t.deletedAt);
  const idx = list.findIndex((t: Task) => t.id === task.id);
  const level = task.indentLevel || 0;
  let n = 1;
  for (let i = idx - 1; i >= 0; i--) {
    const prev = list[i];
    const prevLevel = prev.indentLevel || 0;
    if (prevLevel < level) break;
    if (prevLevel === level) {
      if (prev.type === 'numbered') n++;
      else break;
    }
  }
  return n;
};
const toggleCollapse = (task: Task) => {
  if (!task.payload) task.payload = {};
  task.payload.collapsed = !task.payload.collapsed;
};

// === 页面链接 [[ 与反向链接（对齐 Notion 的双向链接） ===
const PAGE_LINK_RE = /<a[^>]+data-page-id="([^"]+)"[^>]*>/g;
const getLinkedPageIds = (page: Page): string[] => {
  const ids = new Set<string>();
  for (const t of page.tasks) {
    if (!t.content) continue;
    let m: RegExpExecArray | null;
    PAGE_LINK_RE.lastIndex = 0;
    while ((m = PAGE_LINK_RE.exec(t.content))) ids.add(m[1]);
  }
  return [...ids];
};
// 引用了当前页面的其它页面（含引用处的上下文摘要）
// 反链：原本是 computed，而它读取了「所有页的所有块内容」，于是每敲一个键都会触发一次全库扫描
// （121 页 / 上万块，实测约 4ms 每次击键）。改为放在 watch 回调里算——watch 回调不收集响应式依赖——
// 只在「切页 / 增删页 / 一次数据提交之后」防抖重建。
const backlinks = ref<Array<{ page: Page; excerpt: string }>>([]);
let backlinksTimer: ReturnType<typeof setTimeout> | null = null;
const rebuildBacklinks = () => {
  const current = activePage.value;
  if (!current) { backlinks.value = []; return; }
  const result: Array<{ page: Page; excerpt: string }> = [];
  for (const p of pages.value) {
    if (p.id === current.id || p.deletedAt) continue;
    if (!getLinkedPageIds(p).includes(current.id)) continue;
    const hit = p.tasks.find((t: Task) => !t.deletedAt && t.content?.includes(`data-page-id="${current.id}"`));
    const plain = (hit?.content ?? '').replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();
    result.push({ page: p, excerpt: plain.slice(0, 80) || '（链接）' });
  }
  backlinks.value = result;
};
const scheduleBacklinks = (delay: number) => {
  if (backlinksTimer) clearTimeout(backlinksTimer);
  backlinksTimer = setTimeout(rebuildBacklinks, delay);
};
watch([() => pages.value.length, activePageId], () => scheduleBacklinks(120), { immediate: true });
watch(dataVersion, () => scheduleBacklinks(600));

const mentionTaskId = ref<string | null>(null);
const mentionIndex = ref(0);
const mentionQuery = ref('');
const filteredMentionPages = computed(() => {
  const q = mentionQuery.value.trim().toLowerCase();
  const pool = pages.value.filter(p => p.id !== activePageId.value);
  if (!q) return pool.slice(0, 8);
  return pool.filter(p => (p.title || '无标题').toLowerCase().includes(q)).slice(0, 8);
});
const closeMention = () => { mentionTaskId.value = null; mentionQuery.value = ''; mentionIndex.value = 0; };
const insertPageLink = (taskId: string, pageId: string | null) => {
  if (!activePage.value) return;
  let targetId = pageId;
  if (!targetId) {
    // 无匹配时新建同名页面并链接（对齐 Notion 的 "+ Add new page"）
    const newPage: Page = { id: newPageId(), title: mentionQuery.value.trim() || '无标题', tasks: [], parentId: null, isFavorite: false, isExpanded: true };
    pages.value.push(newPage);
    markDirty(newPage.id);   // 统一走本地变更入口，不再 REST / WS 双写
    targetId = newPage.id;
  }
  const target = pages.value.find(p => p.id === targetId);
  const title = target?.title || '无标题';
  const task = activePage.value.tasks.find((t: Task) => t.id === taskId);
  if (!task) { closeMention(); return; }
  // 切流模式：直接把页面链接节点插进块内 ProseMirror 编辑器（删掉光标前的 [[ 前缀）。
  if (yjsCutoverOn.value && cutoverReady.value && blockEditors.value[taskId]) {
    blockEditors.value[taskId].insertPageLink(targetId, title);
    closeMention();
    setFocusConfig(taskId, 'end');
    return;
  }
  // 默认路径：把页面链接作为 HTML 拼回 task.content。
  // 去掉行内尚未闭合的 [[ 前缀
  const cleaned = task.content.replace(/\[\[([^\[\]]*)?$/, '');
  const linkHtml = `<a data-page-id="${targetId}" href="#${targetId}">${title}</a>`;
  updateTask(taskId, { content: cleaned + linkHtml });
  closeMention();
  setFocusConfig(taskId, 'end');
};

// === 导出 Markdown ===
const htmlToMarkdown = (html: string): string => {
  let s = html;
  s = s.replace(/<br\s*\/?>/gi, '\n');
  s = s.replace(/<\/(strong|b)>/gi, '**').replace(/<(strong|b)>/gi, '**');
  s = s.replace(/<\/(em|i)>/gi, '*').replace(/<(em|i)>/gi, '*');
  s = s.replace(/<\/(del|strike)>/gi, '~~').replace(/<(del|strike)>/gi, '~~');
  s = s.replace(/<code>/gi, '`').replace(/<\/code>/gi, '`');
  s = s.replace(/<a[^>]*data-page-id="[^"]*"[^>]*>([^<]*)<\/a>/gi, '[[$1]]');
  s = s.replace(/<a[^>]*href="([^"]*)"[^>]*>([^<]*)<\/a>/gi, '[$2]($1)');
  s = s.replace(/<[^>]+>/g, '');
  return s.replace(/&nbsp;/g, ' ').replace(/&amp;/g, '&').replace(/&lt;/g, '<').replace(/&gt;/g, '>');
};
const escapeMdText = (s: string) => s.replace(/[\\`*_[\]]/g, c => `\\${c}`);
const exportMarkdown = () => {
  const page = activePage.value;
  if (!page) return;
  const pageMd = (p: Page, depth: number): string => {
    const lines: string[] = [`${'#'.repeat(Math.min(depth + 1, 6))} ${p.title || '无标题'}`, ''];
    for (const t of p.tasks) {
      if (t.deletedAt) continue;
      const text = htmlToMarkdown(t.content || '');
      const indent = '  '.repeat(t.indentLevel || 0);
      switch (t.type) {
        case 'h1': lines.push(`${indent}# ${text}`, ''); break;
        case 'h2': lines.push(`${indent}## ${text}`, ''); break;
        case 'h3': lines.push(`${indent}### ${text}`, ''); break;
        case 'bullet': lines.push(`${indent}- ${text}`); break;
        case 'numbered': lines.push(`${indent}1. ${text}`); break;
        case 'todo': lines.push(`${indent}- [${t.completed ? 'x' : ' '}] ${text}`); break;
        case 'quote': lines.push(`${indent}> ${text}`, ''); break;
        case 'callout': lines.push(`${indent}> ${t.payload?.icon || '💡'} ${text}`, ''); break;
        case 'toggle': lines.push(`${indent}<details><summary>${text}</summary>`, '', `${indent}</details>`, ''); break;
        case 'divider': lines.push('', '---', ''); break;
        case 'codeblock': lines.push('```' + (t.payload?.language || ''), t.payload?.code || '', '```', ''); break;
        case 'image': {
          const u = String(t.payload?.url ?? '');
          // asset: 引用是本地存储指针，导出无意义，标为占位说明；
          // data:/http: 才可能有实际内容
          if (!u) lines.push('<!-- 未上传图片 -->', '');
          else if (u.startsWith('asset:')) lines.push('<!-- 图片：本地资产，未随文档导出 -->', '');
          else lines.push(`![](${u.slice(0, 80)})`, '');
          break;
        }
        case 'kanban': {
          lines.push('<!-- 看板 -->');
          for (const col of t.payload?.columns ?? []) {
            lines.push(`**${col.title}**`);
            for (const c of col.cards) lines.push(`- ${escapeMdText(c.text)}`);
          }
          lines.push('');
          break;
        }
        default: lines.push(`${indent}${text}`, '');
      }
    }
    return lines.join('\n');
  };
  // 连同子页面一起导出（Notion 导出时每个子页面一个文件，这里合并为一个 md）
  const collect = (parentId: string | null, depth: number): string[] => {
    const out: string[] = [];
    for (const child of pages.value.filter(p => p.parentId === parentId)) {
      out.push(pageMd(child, depth));
      out.push(...collect(child.id, depth + 1));
    }
    return out;
  };
  const body = [pageMd(page, 0), ...collect(page.id, 1)].join('\n\n---\n\n');
  const blob = new Blob([body], { type: 'text/markdown;charset=utf-8' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = `${(page.title || 'untitled').replace(/[\\/:*?"<>|]/g, '_')}.md`;
  a.click();
  URL.revokeObjectURL(url);
};

// === 整库导出为 ZIP（Notion 风格：每篇一个 .md + 图片二进制放进 images/）===
let exportingZip = false;
const exportToast = ref('');
let exportToastTimer: ReturnType<typeof setTimeout> | null = null;
const flashDataMsg = (m: string) => {
  exportToast.value = m;
  if (exportToastTimer) clearTimeout(exportToastTimer);
  exportToastTimer = setTimeout(() => { exportToast.value = ''; }, 3200);
};
const mimeExt = (type: string): string => {
  const m = /image\/(png|jpe?g|gif|webp|svg|bmp|avif)/.exec(type || '');
  if (!m) return 'png';
  const sub = m[1].toLowerCase();
  return sub === 'jpeg' ? 'jpg' : sub;
};
// === 整库导出为 ZIP（Notion 风格、可无损再导入）===
// 与旧版的关键区别（旧版内联子页 + [[标题]] 链接 → 层级/页间链接丢失）：
//   1) 每页一个独立 .md，子页按层级建文件夹（pages/<父>/<子>.md），对齐 Notion「为子页建文件夹」——
//      导入端用文件夹推断 parentId，层级原样还原；
//   2) 图标/封面用 frontmatter（--- icon/cover ---）携带，导入端还原（封面若是图则重新落库）；
//   3) 页面间链接写成「从源目录到目标 md 的相对路径」，导入端归一化后还原成页内跳转（data-page-id）；
//   4) 图片仍放进全局 images/，块内引用写成 images/<id>.<ext>，导入端取回重存。
// 局限（与 Notion 导出一致，JSON 全库备份才完整）：md 本身无法表达封面渐变以外的富样式，
//      但图标/封面/层级/链接/图片/正文格式都已无损。
const exportAllMarkdownZip = async () => {
  if (exportingZip) return;
  const live = pages.value.filter((p) => !p.deletedAt);
  if (!live.length) { flashDataMsg('没有可导出的文档'); return; }
  exportingZip = true;
  try {
    const usedAssets = new Set<string>();
    // 文件名只清文件系统非法字符、保留原文（含空格），不截断（120 兜底）→ 标题无损往返。
    const safeName = (t: string) => (t || 'untitled').replace(/[\\/:*?"<>|]/g, '_').trim().slice(0, 120) || 'untitled';
    const byId = new Map(live.map((p) => [p.id, p]));
    const roots = live.filter((p) => p.parentId === null || !byId.has(p.parentId)); // 含父页已删的孤儿页

    // 1) 分配每个页面的 md 路径（按层级建文件夹；同级同名加 _2 去重）
    const pageSegs = new Map<string, string[]>(); // id -> 从 pages/ 起的路径段（含文件名，不含 .md）
    const usedBase = new Map<string, number>();
    const assign = (p: Page, parentSegs: string[]) => {
      const base = safeName(p.title);
      const key = parentSegs.join('/') + ' ' + base;
      const n = usedBase.get(key) ?? 0; usedBase.set(key, n + 1);
      const fname = n === 0 ? base : `${base}_${n + 1}`;
      const segs = [...parentSegs, fname];
      pageSegs.set(p.id, segs);
      for (const c of live.filter((x) => x.parentId === p.id)) assign(c, segs);
    };
    for (const r of roots) assign(r, []);

    // 2) 收集全部要导出的图片资产（块内图片 + 封面图）
    for (const p of live) {
      for (const t of p.tasks) {
        if (t.deletedAt) continue;
        if (t.type === 'image') { const u = String(t.payload?.url ?? ''); if (u.startsWith('asset:')) usedAssets.add(u.slice('asset:'.length)); }
      }
      if (p.cover && /^asset:/i.test(p.cover)) usedAssets.add(p.cover.slice('asset:'.length));
    }
    const assetExt = new Map<string, string>();
    const assetBlobs = new Map<string, Blob>();
    for (const id of usedAssets) {
      const blob = await getAsset(`asset:${id}`);
      if (blob) { assetBlobs.set(id, blob); assetExt.set(id, mimeExt(blob.type)); }
    }

    // 3) 页面间链接：从源页目录到目标 md 的相对路径（支持 ../ 跨层级，导入端据此还原页内跳转）
    const encSeg = (s: string) => s.replace(/ /g, '%20'); // 链接里的空格编码，导入端会解码
    const linkHref = (fromId: string, toId: string): string => {
      const a = pageSegs.get(fromId), b = pageSegs.get(toId);
      if (!a || !b) return '#';
      const fromDir = a.slice(0, -1), toDir = b.slice(0, -1), fileName = b[b.length - 1];
      let i = 0;
      while (i < fromDir.length && i < toDir.length && fromDir[i] === toDir[i]) i++;
      const up = fromDir.length - i;
      const segs = Array(up).fill('..').concat(toDir.slice(i)).concat([fileName]);
      return segs.map(encSeg).join('/') + '.md';
    };
    const ANCHOR_RE = /<a\b([^>]*?)\bdata-page-id="([^"]+)"([^>]*)>([\s\S]*?)<\/a>/gi;
    const zipHtmlToMd = (content: string, linkResolver: (id: string) => string): string => {
      const pre = content.replace(ANCHOR_RE, (_m, _a, id: string, _b, inner: string) => {
        const href = linkResolver(id);
        const label = (inner.replace(/<[^>]+>/g, '').trim()) || '链接';
        return `[${label}](${href})`;
      });
      return htmlToMarkdown(pre);
    };
    const imgRef = (id: string): string =>
      assetBlobs.has(id) ? `images/${id}.${assetExt.get(id)}` : `<!-- 图片缺失: asset:${id} -->`;
    const coverRef = (p: Page): string => {
      const c = p.cover ?? '';
      if (!c) return '';
      if (c.startsWith('asset:')) { const id = c.slice('asset:'.length); return imgRef(id); }
      return c;
    };

    // 4) 逐页生成 md（只写本页自有块；封面/图标用 frontmatter 携带，保证无损）
    const blockMd = (t: Task, pageId: string): string => {
      const indent = '  '.repeat(t.indentLevel || 0);
      const text = zipHtmlToMd(t.content || '', (id) => linkHref(pageId, id));
      switch (t.type) {
        case 'h1': return `${indent}# ${text}`;
        case 'h2': return `${indent}## ${text}`;
        case 'h3': return `${indent}### ${text}`;
        case 'bullet': return `${indent}- ${text}`;
        case 'numbered': return `${indent}1. ${text}`;
        case 'todo': return `${indent}- [${t.completed ? 'x' : ' '}] ${text}`;
        case 'quote': return `${indent}> ${text}`;
        case 'callout': return `${indent}> ${t.payload?.icon || '💡'} ${text}`;
        case 'toggle': return `${indent}<details><summary>${text}</summary>\n\n${indent}</details>`;
        case 'divider': return '---';
        case 'codeblock': return '```' + (t.payload?.language || '') + '\n' + (t.payload?.code || '') + '\n```';
        case 'image': {
          const u = String(t.payload?.url ?? '');
          if (!u) return '<!-- 未上传图片 -->';
          if (u.startsWith('asset:')) return `![image](${imgRef(u.slice('asset:'.length))})`;
          return `![](${u})`; // 外链图原样保留，导入端会尝试下载
        }
        case 'kanban': {
          const lines = ['<!-- 看板 -->'];
          for (const col of t.payload?.columns ?? []) { lines.push(`**${col.title}**`); for (const c of col.cards) lines.push(`- ${escapeMdText(c.text)}`); }
          return lines.join('\n');
        }
        default: return `${indent}${text}`;
      }
    };
    const pageMd = (p: Page): string => {
      const fm: string[] = [];
      if (p.icon) fm.push(`icon: ${p.icon}`);
      const cov = coverRef(p); if (cov) fm.push(`cover: ${cov}`);
      const fmBlock = fm.length ? `---\n${fm.join('\n')}\n---\n` : '';
      const body = [`# ${p.title || '无标题'}`, ''];
      for (const t of p.tasks) { if (t.deletedAt) continue; const b = blockMd(t, p.id); if (b) body.push(b, ''); }
      return fmBlock + body.join('\n');
    };

    const enc = new TextEncoder();
    const files: Record<string, Uint8Array> = {};
    for (const p of live) {
      const segs = pageSegs.get(p.id)!;
      files[`pages/${segs.map(encSeg).join('/')}.md`] = enc.encode(pageMd(p));
    }
    for (const [id, blob] of assetBlobs) {
      files[`images/${id}.${assetExt.get(id)}`] = new Uint8Array(await blob.arrayBuffer());
    }
    if (!Object.keys(files).length) { flashDataMsg('没有可导出的内容'); return; }
    const { zipSync } = await import('fflate');
    const zipped = zipSync(files);
    const blob = new Blob([zipped], { type: 'application/zip' });
    const url = URL.createObjectURL(blob);
    const a = document.createElement('a');
    a.href = url;
    a.download = `nexus-导出-${new Date().toISOString().slice(0, 10)}.zip`;
    a.click();
    URL.revokeObjectURL(url);
    flashDataMsg(`已导出 ${live.length} 篇文档 / ${assetBlobs.size} 张图片（ZIP，可无损再导入）`);
  } finally {
    exportingZip = false;
  }
};

// === 块选择态（对齐 Notion：Esc 选中当前块，↑↓ 扩展，Enter 回到编辑） ===
const selectedTaskIds = ref<Set<string>>(new Set());
const blockSelectMode = ref(false);
const clearBlockSelection = () => { selectedTaskIds.value = new Set(); blockSelectMode.value = false; };
const selectSingleBlock = (id: string) => { selectedTaskIds.value = new Set([id]); blockSelectMode.value = true; };
const isBlockSelected = (id: string) => selectedTaskIds.value.has(id);
// 以最后一个被加入选区的块为锚点，向上/向下扩展整块选择
const extendBlockSelection = (dir: -1 | 1) => {
  const list = visibleTasks.value;
  if (list.length === 0) return;
  const ids = [...selectedTaskIds.value];
  const anchorIdx = list.findIndex((t: Task) => t.id === ids[ids.length - 1]);
  if (anchorIdx === -1) { selectSingleBlock(list[0].id); return; }
  const nextIdx = anchorIdx + dir;
  if (nextIdx < 0 || nextIdx >= list.length) return;
  const nextId = list[nextIdx].id;
  const next = new Set(selectedTaskIds.value);
  // 反向移动时收缩选区，正向移动时扩展（Notion 行为）
  if (dir < 0 && ids.length > 1 && isBlockSelected(list[nextIdx + 1]?.id ?? '')) next.delete(ids[ids.length - 1]);
  else next.add(nextId);
  selectedTaskIds.value = next;
  blockSelectMode.value = true;
};
const deleteSelectedBlocks = () => {
  if (!activePage.value || selectedTaskIds.value.size === 0) return;
  const list = activePage.value.tasks;
  // 记录第一个被删块的位置，删除后把光标交还给相邻的可编辑块
  // （否则图片/看板这类非文本块删掉后光标悬空，用户无处继续打字）
  // 只在「活块」里找相邻块：墓碑块仍留在数组中，不能把光标交给它。
  const live = list.filter((t: Task) => !t.deletedAt);
  const ids = new Set(selectedTaskIds.value);
  const firstDeletedIdx = live.findIndex((t: Task) => ids.has(t.id));
  const before = firstDeletedIdx > 0 ? live[firstDeletedIdx - 1] : null;
  const after = firstDeletedIdx >= 0 ? live.slice(firstDeletedIdx + 1).find((t: Task) => !ids.has(t.id)) : null;

  softDeleteTasks(ids);
  clearBlockSelection();
  selectedMediaId.value = null;

  // 优先落在前一个块的末尾；没有可编辑的前块则落在后一个块的开头；都没有则新建
  const target = (before && EDITABLE_TYPES.includes(before.type)) ? { id: before.id, pos: 'end' as const }
    : (after && EDITABLE_TYPES.includes(after.type)) ? { id: after.id, pos: 'start' as const }
    : null;
  if (target) { setFocusConfig(target.id, target.pos); return; }

  const newId = newBlockId();
  const last = [...list].reverse().find((t: Task) => !t.deletedAt);
  list.push({ id: newId, type: 'text', content: '', completed: false, indentLevel: 0, prevId: last?.id ?? null });
  list.splice(0, list.length, ...writePrevIds(list));
  if (activePage.value) markStructureDirty(activePage.value.id);
  setFocusConfig(newId, 'start');
};
const duplicateSelectedBlocks = () => {
  if (!activePage.value || selectedTaskIds.value.size === 0) return;
  const list = activePage.value.tasks;
  const picked = list.filter((t: Task) => selectedTaskIds.value.has(t.id));
  const lastIdx = list.findIndex((t: Task) => t.id === picked[picked.length - 1].id);
  const copies = picked.map((t: Task) => ({ ...t, id: newBlockId() }));
  list.splice(lastIdx + 1, 0, ...copies);
};

// === 同步状态交互 ===
// 后端离线时前端已停止自动重连（纯本地模式），这里提供手动重试入口
const onSyncIndicatorClick = () => {
  if (syncStatus.value === 'connecting') return; // 正在连接中不重复触发
  void retrySync();
};

/**
 * 存储初始化：把历史数据从 localStorage 搬到 IndexedDB，确认可用后切换存储。
 *
 * 必须在 initSync 之前调用并 await —— initSync 的 loadLocal() 依赖「当前 store」，
 * 若此时还没切换，就会读到 localStorage 里的旧快照并在之后覆盖掉 IndexedDB 的新数据。
 */
const initStorage = async (): Promise<void> => {
  try {
    const { idbStore, migrateFromLocalStorage, requestPersistence, probeIdb } = await import('../composables/idbStore');
    const { setStore } = await import('../composables/storage');
    await migrateFromLocalStorage(['nexus_matrix_pages_v3', 'nexus_image_provider_keys']);
    // 关键：切换存储前必须真实读写一轮确认可用。
    // 只看异常是不够的——migrateFromLocalStorage 内部会 catch 吞错，
    // 会导致「迁移实际失败却照常切到失效存储」，之后所有写入静默丢失。
    const ok = await probeIdb();
    if (!ok) throw new Error('IndexedDB 读写探针未通过');
    setStore(idbStore);
    await requestPersistence();
    // 探针用的临时键在成功后清掉，避免脏数据
    await idbStore.remove('__nexus_probe__').catch(() => { /* 清理失败无碍 */ });
  } catch (e) {
    // 迁移失败不影响使用：仍留在 localStorage，但必须让用户知道
    console.warn('[NEXUS] IndexedDB 迁移失败，继续使用 localStorage', e);
    setStorageWarning('本地存储降级：数据暂存在 localStorage，存在被系统清理的风险。请及时导出备份。');
  }
};

// hash 恢复等待标记：刷新后若 URL 带 #pageId 但该页还没加载完，先按 hash 等着，
// 期间禁止 activePage 兜底跳到第一篇（否则会把要恢复的页冲掉 → 「刷新后内容变成另一篇」）。
let hashPending = false;

onMounted(async () => {
  // 先捕获原始 hash（在任何兜底/同步改写它之前），并标记「等待按 hash 恢复」。
  // 必须早于 initSync：initSync 装载 pages 的瞬间，activePage 兜底 watch 会因 activePageId
  // 仍是 'default-page' 而跳到第一篇并改写 hash——不提前置 hashPending 就会把要恢复的页冲掉
  // （表现为「刷新后内容变成第一篇文档」）。
  const hash = window.location.hash.slice(1);
  if (hash) hashPending = true;
  // 【关键顺序】存储初始化**必须**在 initSync 之前完成并 await。
  //
  // 历史缺陷：迁移原本放在 initSync 之后「异步不阻塞首屏」，于是 initSync 里的
  // loadLocal() 用的是默认存储 localStorage，读到的是**迁移前的旧快照**；随后
  // setStore(idbStore) 切换，watch 又把这份旧快照写回 IndexedDB，
  // 直接覆盖上次会话存进去的新数据 —— 表现为「重开 App 数据回到旧版本/丢失」。
  // 首屏多等几十毫秒远不如数据正确性重要。
  await initStorage();
  loadRecentPages();   // 载入「最近访问」列表（本地 localStorage）

  // LocalFirst: 读本地 -> 远端握手对齐 -> 建立 WebSocket -> 变更自动持久化+广播
  await initSync(pages as any);
  // 原生壳（Android Compose）只读桥：查询页面/同步状态、反向打开页面
  installNativeBridge(pages as any, activePageId);
  // 刷新后用 hash 恢复「上次选中的页」（hash 已在 onMounted 开头捕获）。若该页尚未就绪
  // （仅经 WS 同步稍后到达），先等着，不跳第一篇——否则表现为「刷新后内容变成另一篇文档」。
  const restoreFromHash = (): boolean => {
    if (hash && pages.value.find(p => p.id === hash)) { activePageId.value = hash; hashPending = false; return true; }
    return false;
  };
  if (!restoreFromHash()) {
    if (!hash) {
      if (pages.value.length > 0) {
        // 跳过已删除（墓碑）页面，避免首屏默认选中墓碑页导致主编辑区空白
        const live = pages.value.find(p => !p.deletedAt) || pages.value[0];
        activePageId.value = live.id;
        window.history.replaceState(null, '', `#${activePageId.value}`);
      }
    } else if (pages.value.length > 0 && !pages.value.find(p => p.id === hash)) {
      // hash 指向的页不存在/已删：放弃等待并显式回退第一篇（不能只靠兜底 watch——activePage 未变化它不会再触发）
      hashPending = false;
      const live = pages.value.find(p => !p.deletedAt) || pages.value[0];
      if (live) { activePageId.value = live.id; window.history.replaceState(null, '', `#${live.id}`); }
    } else {
      // 页还没装载：继续等它到达再恢复（hashPending 已在开头置 true）
      const stop = watch(pages, () => {
        if (restoreFromHash()) { hashPending = false; stop(); return; }
        if (pages.value.length > 0 && !pages.value.find(p => p.id === hash)) {
          hashPending = false; stop();
          const live = pages.value.find(p => !p.deletedAt) || pages.value[0];
          if (live) { activePageId.value = live.id; window.history.replaceState(null, '', `#${live.id}`); }
        }
      }, { flush: 'post' });
    }
  }
  // P2 Phase A/B：首屏数据就绪后再挂 Yjs 通道（影子 或 切流），保证种子来自完整页面。
  syncYjsAttach(activePageId.value, activePage.value?.tasks ?? []);
  // 初始选页已定，放行排队中的跨设备会话接力（晚到的 SESSION_STATE 走 watch 直接进）。
  sessionReady = true;
  if (pendingSession) { consumeSession(pendingSession); pendingSession = null; }
  // 接力只在冷启动的短窗口内有效：设备已开着、只是暂时没选页时，
  // 不能被另一台设备稍后的一次操作突然抢走屏幕（接力 ≠ 实时强推）。
  setTimeout(() => { sessionRestorePending = false; }, 30000);
  window.addEventListener('hashchange', () => {
     const newHash = window.location.hash.slice(1);
     // 显式 hash 导航也是「用户选择」，此后不再接受会话接力的切页
     if (newHash) sessionRestorePending = false;
     if (newHash && pages.value.find(p => p.id === newHash)) activePageId.value = newHash;
  });

  // 移动端视图栈初始化：监听形态切换。
  // 首屏默认停在「列表页」（对齐 Notion 冷启动 / 登录回跳）。
  updateIsMobile();
  window.addEventListener('resize', updateIsMobile);
  // 接管安卓系统/手势返回：内容页→列表页，列表页→退出 App（替代原生默认直接退出）。
  // 不再依赖 Capacitor 的 backButton 事件：在 targetSdk>=34 的预测性返回手势下，系统不再回调
  // onBackPressed（Capacitor 据此发 backButton），导致手势返回失灵（即此前「边缘滑回失效」的回归）。
  // 改为由原生层（MainActivity）注册 OnBackInvokedCallback 后调用 window.__nexusBack，
  // 这里把返回逻辑挂到该全局函数上即可（见 MainActivity 的 dispatchBackToWeb）。
  (window as any).__nexusBack = onBackButton;
  // 应用内边缘右滑返回（触屏手势）：capture 阶段捕获，不拦截正常滚动/点按。
  document.addEventListener('touchstart', onSwipeBackStart, {capture: true, passive: true});
  document.addEventListener('touchend', onSwipeBackEnd, {capture: true, passive: true});
  document.addEventListener('touchcancel', onSwipeBackEnd, {capture: true, passive: true});
  // 只有 URL 带明确 #pageId（用户主动打开过文档 / 外部深链 / 刷新恢复上次位置）
  // 才直接进入内容页；否则一律停在列表页。
  //
  // 旧逻辑在这里无条件 enterContent()，而 activePageId 在无 hash 时会被兜底成第一篇
  // （包含 initSync 建出的种子欢迎页）——于是每次安装/冷启动，以及 Google 登录成功
  // 后深链回跳重载 SPA（loadUrl 的 URL 不带 hash），都被强制拉进那篇默认文档。
  // Notion 移动端首屏是「最近访问 / 页面列表」，登录完成后也回到列表由用户再选文档，
  // 不会硬塞一篇写死的欢迎文档进来。桌面端不受影响（分栏布局不看 mobileView）。
  if (isMobile.value && hash && activePage.value) enterContent();

  // 初始同步受控下拉刷新状态（确保原生桥就绪后状态已下发：列表页允许、内容页禁用、浮层打开时禁用）
  if (isMobile.value) {
    setNativePullRefresh(mobileView.value === 'list' && !overlayOpen.value);
    const lel = listScrollRef.value;
    setNativeListAtTop(!lel || lel.scrollTop <= 0);
  }

  // 离场落盘：防抖 500ms 意味着切走/杀进程会丢掉最后一批改动。
  // 移动端 App 切后台极易被回收，这里在隐藏与卸载时强制 flush。
  // pagehide 比 beforeunload 在移动端（iOS Safari / WebView）可靠得多。
  const flush = () => flushPendingSave();
  window.addEventListener('pagehide', flush);
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'hidden') {
      flush();
      return;
    }
    // 阶段一 1.4：移动端切回前台时自动重连。
    // WebView 切后台 WebSocket 即被系统回收，且重连达上限后会转入「纯本地模式」
    // 等用户手动点——但移动端用户很难发现状态按钮。这里回到前台且处于离线时
    // 自动触发 retrySync()，无需手动干预，保证多端数据联动及时恢复。
    // 密钥已被服务端明确拒绝时不再自动重试（每次回前台都会被 403 拒一遍，
    // 状态在 LOCAL/LINK 之间反复横跳）；改密钥走设置页保存重载全新 initSync。
    if (syncStatus.value === 'offline' && !lastAuthError.value) {
      retrySync();
    }
  });

  // 全局点击关闭转换区块浮窗
  const handleGlobalClick = (e: MouseEvent) => {
    const target = e.target as HTMLElement;
    // 这里已经只监听真实 pointerdown：合成鼠标事件进不来，无需再做时序抑制。
    // 工具条 / 遮罩 / 弹窗内部点击一律不参与「点击外部关闭」：
    // 工具条按钮在 pointerdown 打开浮层，随后的合成 mousedown 不能再把 isOpen 置回 false；
    // 遮罩自己的 @click（closeFromBackdrop）负责关闭，且不应顺手隐藏常驻工具条。
    if (target.closest('.format-toolbar, .nexus-overlay-backdrop, .nexus-link-dialog')) return;
    // 点击菜单自身时不关闭（菜单上有 @click.stop / @mousedown.prevent）
    if (target.closest('.action-menu-popup, .action-menu-sheet, .nexus-sheet, .nexus-search-sheet')) return;
    // 链接弹窗内的点击不触发任何关闭逻辑（否则恢复选区前选区就被清了）
    if (target.closest('.fixed.inset-0.z-\\[60\\]')) return;
    // 触屏浮层打开期间，补发 / 延迟的 pointerdown 一律不参与「点击外部关闭」：
    // 浮层只由遮罩的真实 touch 手势、系统返回键或菜单项自己关闭。
    if (isCoarsePointer.value && overlayOpen.value) return;
    actionMenuConfig.value.isOpen = false;
    // 点击工具栏自身时不关闭，否则按钮的 mousedown 还没执行选区就被清掉了
    if (!target.closest('.format-toolbar')) hideFormatToolbar();
    if (!target.closest('.task-item-container')) clearBlockSelection();
    // 图标选择器自身处理外部点击，这里只兜底页面级关闭
    if (!target.closest('.icon-picker-popup')) closeIconPicker();
    if (!target.closest('.cover-picker-popup')) closeCoverPicker();
    // 点击封面以外的区域收起组合按键；封面自身与操作条不算外部点击
    if (!target.closest('.cover-action-bar, .page-cover') && !coverRepositioning.value) {
      coverActionsVisible.value = false;
    }
  };
  // 只在真实 pointerdown 上做「点击外部关闭」。触屏补发的合成鼠标事件
  // （mousedown/mouseup/click）以及输入法附带事件都不派发 pointerdown，
  // 因此无论被讯飞延迟到 400ms 还是 800ms，都进不了这个入口把刚开的浮层秒关。
  // 真实点击行为完全一致，只是比 mousedown 早一瞬间。
  // 阅读模式解锁：只有真实落在内容块上的按压才退出阅读模式，随后浏览器原生
  // 聚焦、落光标并弹键盘。程序化 / WebView 自动聚焦不经过这条路径。
  const unlockReadingMode = (e: Event) => {
    if (!readingMode.value || !isMobile.value) return;
    const target = e.target as HTMLElement | null;
    if (target?.closest?.('.ce-block')) readingMode.value = false;
  };
  document.addEventListener('touchstart', unlockReadingMode, { capture: true, passive: true });
  document.addEventListener('pointerdown', unlockReadingMode, { capture: true, passive: true });
  document.addEventListener('pointerdown', handleGlobalClick);
  // 手势边界：capture 阶段（早于按钮处理器与上面的 bubble 监听）记录新手势起点
  document.addEventListener('pointerdown', () => { overlayGestureConsumedSeq = overlayGestureSeq; }, { capture: true, passive: true });

  // Escape 键关闭浮窗
  const handleEscape = (e: KeyboardEvent) => {
    if (e.key !== 'Escape') return;
    // 触屏设备没有物理 Esc 键：讯飞 / 百度等输入法在焦点切换、收键盘时经常附带
    // 派发一次 Escape（可能延迟数百毫秒），它不是用户按的取消键。旧逻辑会把它
    // 当成「关浮层」甚至「返回列表」，表现就是 T⇄ 面板闪一下。触屏一律忽略，
    // 浮层由系统返回键 / 点遮罩关闭；桌面形态仍保留原有 Esc 行为。
    if (isCoarsePointer.value) return;
    if (overlayInOpeningGesture()) return;
    // 全屏 / 带遮罩的新面板优先关闭，不要直接把用户踢回列表页
    if (anyMobileSheetOpen.value) { closeMobileSheets(); return; }
    // 转换区块面板也要优先关闭：它不在 anyMobileSheetOpen 里，旧逻辑会直接 goToList()
    if (actionMenuConfig.value.isOpen) { actionMenuConfig.value.isOpen = false; return; }
    // 页面「⋯」菜单打开时优先关闭它
    if (sidebarMenu.value) { closeSidebarMenu(); return; }
    // 移动端内容页优先：Esc 走「返回列表」（与系统返回一致）
    if (isMobile.value && mobileView.value === 'content') { goToList(); return; }
    // 链接弹窗优先：它内部输入框已自行处理 Esc，这里兜底非输入焦点触发的情况
    if (linkDialog.value.visible) { closeLinkDialog(); return; }
  };
  document.addEventListener('keydown', handleEscape);
  document.addEventListener('keydown', handleSearchHotkey);
  // 块选择态的复制/剪切：焦点可能在 body 或非块元素上，元素级 @copy 收不到
  document.addEventListener('copy', (e) => onDocumentClipboard(e as ClipboardEvent, false));
  document.addEventListener('cut', (e) => onDocumentClipboard(e as ClipboardEvent, true));

  // 撤销栈基线：初始矩阵入栈，保证第一次 Ctrl+Z 有可回退的状态
  commitHistory();

  // 任何数据变更都记入历史（防抖合并连续输入）；回退期间的变更不入栈。
  // 【性能】这里原本是 watch(pages, ..., { deep: true })，每次击键都要 traverse
  // 全部 156 个页面（实测一次 flush 约 27 万次属性读取）。改为观察 useSync 的
  // dataVersion 计数器：它由「按页订阅」在真正发生变化时递增，零遍历成本。
  watch(dataVersion, () => { if (isRestoring) return; debouncedCommit(); });

  // === 跨行鼠标选区支持（自建逻辑选区，不依赖浏览器跨宿主行为） ===
  // 原则：绝不主动 focus()（会清掉选区），只重建 Range；焦点交给浏览器随 mousedown 自然处理。
  document.addEventListener('mousedown', (e: MouseEvent) => {
    // 移动端：完全交给浏览器原生处理点击聚焦 / 光标定位。
    // 自建逻辑选区（preventDefault + 手动 focus + removeAllRanges/addRange）会让
    // Android WebView 的 IME InputConnection 与 DOM 选区失步，DEL 能删但 commitText
    // 被丢弃（真机「能删不能输」）。桌面保留原引擎，行为不变。
    if (isMobile.value) return;
    const ceBlock = (e.target as HTMLElement).closest('.ce-block') as HTMLElement | null;
    if (!ceBlock) return;
    // 链接 / 控件点击走原生行为（打开链接气泡、聚焦输入框），不接管选区
    if ((e.target as HTMLElement).closest('a, button, input, select, textarea')) return;
    const info = caretInfoFromPoint(e.clientX, e.clientY);
    if (!info) return;
    // 接管选区：屏蔽浏览器原生文字拖选，避免「正选可、反选丢」——原生反向拖选（anchor 在右、
    // focus 在左）会与自建逻辑选区引擎争夺 DOM Selection，mouseup 前反向选区把我们的 range 覆盖成
    // 空，导致反向选择失效。改为完全由 applyLogicalSelection 驱动，正 / 反向行为对称一致（对齐 Notion）。
    e.preventDefault();
    isDragSelecting = true;
    pointerDragged = false;
    selAnchor.value = info;
    selFocus.value = info;
    // preventDefault 已阻止浏览器默认聚焦 / 建光标，手动聚焦目标宿主并落光标到点击点
    const host = inputRefs.value[info.blockId];
    if (host) { host.focus({ preventScroll: true }); applyLogicalSelection(info, info); }
    hideFormatToolbar();
  });

  document.addEventListener('mousemove', (e: MouseEvent) => {
    if (isMobile.value) return;   // 合成鼠标事件在 Android 上不走自建选区引擎
    if (!isDragSelecting || !selAnchor.value) return;
    // 鼠标未按下（单纯划过）时不处理
    if (e.buttons === 0) { isDragSelecting = false; return; }
    const info = caretInfoFromPoint(e.clientX, e.clientY);
    if (!info) return;
    const prev = selFocus.value;
    if (prev && prev.blockId === info.blockId && prev.offset === info.offset) return;
    pointerDragged = true;
    selFocus.value = info;
    applyLogicalSelection(selAnchor.value, info);
  });

  document.addEventListener('mouseup', (e: MouseEvent) => {
    if (isMobile.value) return;   // 移动端由原生 click/touchend 处理
    if (!isDragSelecting) return;
    isDragSelecting = false;

    if (showFormatToolbarForSelection()) return;
    hideFormatToolbar();

    // 仅「未拖动」的纯单击才把光标定位到抬起处；拖动（正 / 反向拖选）一律保留已有选区，
    // 避免把一次有效的反选误清成单点（旧逻辑无此守卫，反选拖完后会被重置）。
    if (!pointerDragged) {
      const ceBlock = (e.target as HTMLElement).closest('.ce-block') as HTMLElement | null;
      if (ceBlock && selAnchor.value?.blockId === ceBlock.dataset.taskId) {
        const info = caretInfoFromPoint(e.clientX, e.clientY);
        if (info) { selFocus.value = info; applyLogicalSelection(info, info); }
      }
    }
    // 跨块拖选后必须保留逻辑选区：原生 Selection 在多个 contenteditable 之间
    // 只保留首块（实测 Selection.toString() 只有第一行），复制/剪切若依赖它就会丢行。
    // 纯单击或拖完没有形成有效选区时才清空。
    if (!pointerDragged || !hasTextSelection()) {
      selAnchor.value = null; selFocus.value = null;
    }
  });

  // 安卓 WebView 长按选词由系统建立 DOM Selection，只派发 selectionchange，
  // 不派发 mouseup —— 旧逻辑因此只会在桌面鼠标选区后显示格式工具栏，手机上
  // 选中文字只剩系统级 ActionMode（复制/全选/分享），无法加粗/斜体/加链接。
  // 触屏下统一监听 selectionchange：光标落在 .ce-block 内即常驻可编辑工具条
  // （不再要求先选中文字），formatToolbarStyle 在触屏会吸底并放大触摸目标。
  // 系统原生菜单保留在顶部，用于复制/粘贴，二者不冲突。
  // 防抖 120ms：拖动系统选区手柄时 selectionchange 高频触发，避免工具栏反复重排。
  // 桌面仍只走 mouseup，保持原有行为一像素不变。
  let selChangeTimer: number | null = null;
  document.addEventListener('selectionchange', () => {
    // 长按守卫：系统选词会派发 selectionchange，此时不要把「长按块菜单」叠上去
    lastSelectionChangeAt = Date.now();
    if (!isCoarsePointer.value) return;
    if (selChangeTimer != null) window.clearTimeout(selChangeTimer);
    selChangeTimer = window.setTimeout(() => {
      selChangeTimer = null;
      const s = window.getSelection();
      const hasRange = !!(s && !s.isCollapsed);
      if (!showFormatToolbarForSelection()) hideFormatToolbar();
      // 光标 / 选区变了，B I U S 的开关态要跟着变（只写有变化的值）
      refreshFormatStates();
      // 片选时把选区滚到键盘上沿之上：选中的文字与吸底工具栏都保持可见、可编辑
      if (hasRange) scheduleCaretIntoView();
    }, 120);
  });

  // 触屏选区起点：用于区分「上下滚动」与「横向拖动选字」两种手势。
  let touchSelectStartX = 0;
  let touchSelectStartY = 0;
  const TOUCH_SCROLL_INTENT_PX = 10;  // 垂直位移超过它 → 判定为滚动，放弃选区手势
  const TOUCH_SELECT_INTENT_PX = 8;   // 水平位移超过它 → 才进入选区引擎

  document.addEventListener('touchstart', (e: TouchEvent) => {
    // 单指触屏选区（移动端必备，且与鼠标路径共用同一套逻辑选区引擎）
    if (e.touches.length !== 1) return;
    const t = e.touches[0];
    const ceBlock = (t.target as HTMLElement).closest('.ce-block') as HTMLElement | null;
    if (!ceBlock) return;
    const info = caretInfoFromPoint(t.clientX, t.clientY);
    if (!info) return;
    isDragSelecting = true;
    pointerDragged = false;
    touchSelectStartX = t.clientX;
    touchSelectStartY = t.clientY;
    selAnchor.value = info;
    selFocus.value = info;
  }, { passive: true });

  // 【滚动卡顿根因修复】
  // 旧实现有两个致命点：① 只要手指落在 .ce-block 上，touchstart 就把 isDragSelecting
  // 置 true，于是用户每一次「上下滑动阅读」都会进入选区引擎，逐帧执行
  // caretInfoFromPoint + applyLogicalSelection（强制同步布局）；② 末尾还调
  // preventDefault() 把滚动拦下，且监听是 passive:false —— 浏览器必须等主线程
  // 处理完 touchmove 才能决定是否滚动。两者叠加就是「页面内上下滑明显卡顿迟钝」。
  //
  // 现在：垂直位移一旦超过阈值就彻底放弃本次选区手势、不碰 DOM、不 preventDefault，
  // 把滚动完整交回合成器线程；只有「以水平拖动为主」时才进入选区引擎。
  // 监听改为 passive:true，普通滚动期间主线程零参与。
  document.addEventListener('touchmove', (e: TouchEvent) => {
    if (!isDragSelecting || e.touches.length !== 1) return;
    const t = e.touches[0];
    const dx = t.clientX - touchSelectStartX;
    const dy = t.clientY - touchSelectStartY;

    // 1) 垂直滑动 = 阅读滚动：取消选区手势（touchend 会因 isDragSelecting=false
    //    直接返回，顺带避免滚动结束后把光标误定位到抬手处）。
    if (Math.abs(dy) > TOUCH_SCROLL_INTENT_PX) {
      isDragSelecting = false;
      selAnchor.value = null;
      selFocus.value = null;
      return;
    }
    // 2) 尚未形成明确横向拖动：直接放过，避免每帧读取/重建 Selection 强制布局
    if (Math.abs(dx) <= TOUCH_SELECT_INTENT_PX) return;

    // 3) 明确的水平拖动才逐帧更新逻辑选区（此时手指几乎不垂直移动，
    //    不再需要 preventDefault 去抑制页面滚动）
    const info = caretInfoFromPoint(t.clientX, t.clientY);
    if (!info) return;
    const prev = selFocus.value;
    if (prev && prev.blockId === info.blockId && prev.offset === info.offset) return;
    pointerDragged = true;
    selFocus.value = info;
    applyLogicalSelection(selAnchor.value!, info);
  }, { passive: true });

  document.addEventListener('touchend', (e: TouchEvent) => {
    if (!isDragSelecting) return;
    isDragSelecting = false;
    // 纯点按未拖动：交给浏览器原生处理聚焦与光标定位。
    // 此前这里会手动 host.focus() + applyLogicalSelection()（removeAllRanges/addRange），
    // 重建的 Range 会让 Android WebView 的 IME InputConnection 与 DOM 选区失步：
    // DEL 键（KeyEvent）能删，但 commitText 被丢弃 → 真机「能删不能输」。
    // 移动端只记录点选块用于遮挡归位，绝不碰 Selection / focus。
    if (!pointerDragged) {
      const t = e.changedTouches[0];
      const info = caretInfoFromPoint(t.clientX, t.clientY);
      if (info) {
        lastTouchedBlockId = info.blockId;
        window.setTimeout(() => {
          // 阅读模式未被真实点击解锁前，绝不补这次 focus（不弹键盘、不落光标）
          if (readingMode.value) return;
          // 兜底：极少数 ROM 上原生点击未聚焦 contenteditable 时才补一次 focus；
          // 正常路径下浏览器已原生聚焦，这里不执行，不会重建 InputConnection。
          const ae = document.activeElement as HTMLElement | null;
          if (!ae?.isContentEditable) {
            const host = inputRefs.value[info.blockId];
            if (host) host.focus({ preventScroll: true });
          }
          scheduleCaretIntoView();
        }, 350);
      }
    }
    if (!pointerDragged || !hasTextSelection()) {
      selAnchor.value = null; selFocus.value = null;
    }
  });
}); // end onMounted

// 持久化与远端广播统一由 useSync 内部 watch 处理
watch(activePageId, (newId) => { if(window.location.hash.slice(1) !== newId) window.location.hash = newId; });
// P1：把激活页告知 useSync，供 4s 对账只扫这一页（防漏保存的过渡安全网）
watch(activePageId, (id) => setReconcilePage(id), { immediate: true });
// P2 Phase A/B：根据开关在「影子双写」与「切流（块正文=CRDT）」之间二选一挂载，
// 二者互斥（共用页面级 Y.Doc 房间）。默认都关闭：连 yjs 运行时都不加载。
const yjsCutoverOn = computed(() => isYjsCutoverEnabled());
const cutoverHandle = ref<any>(null);
watch(cutoverReady, (r) => { cutoverHandle.value = r ? getCutoverHandle() : null; });
const blockEditors = ref<Record<string, any>>({});
const setBlockEditor = (id: string, c: any) => {
  if (c) blockEditors.value[id] = c; else delete blockEditors.value[id];
};
const syncYjsAttach = (pageId: string, tasks: any[]): void => {
  if (isYjsCutoverEnabled()) {
    detachYjsDualWrite();
    void attachYjsCutover(pageId);
  } else {
    detachYjsCutover();
    void attachYjsDualWrite(pageId, tasks);
  }
};
// P2：切页挂/卸 Yjs 通道（影子 或 切流），默认关闭时是纯 no-op（不加载 yjs 运行时）。
watch(activePageId, (id) => syncYjsAttach(id, activePage.value?.tasks ?? []));
// 页面数据可能在挂载之后才到齐（本地存储 / INITIAL_SYNC）：补种子而不重建连接。
watch(() => activePage.value?.tasks?.length ?? 0, () => {
  syncYjsAttach(activePageId.value, activePage.value?.tasks ?? []);
});
// 兜底：激活页无效时（打开了已删除/不存在的页面锚点，或数据异步加载完成前 hash 指向失效），
// 回退到第一个可用页，避免主编辑区空白（移动端侧边栏是默认隐藏的抽屉，空白会更明显）。
// 兜底：激活页无效时（打开了已删除/不存在的页面锚点，或数据异步加载完成前 hash 指向失效），
// 回退到第一个可用页，避免主编辑区空白（移动端侧边栏是默认隐藏的抽屉，空白会更明显）。
// 注意：仅当「当前选中的页确实失效」才回退；不能因 activePage 在数据加载 / 同步替换 pages
// 数组的瞬间短暂为 undefined 就回退，否则会把用户选中的页（含刷新后由 hash 恢复的页）冲掉，
// 表现为「刷新后内容变成另一篇文档」。
watch(activePage, (ap) => {
  if (ap) return;
  if (hashPending) return;   // 正在等 hash 页加载，别跳第一篇把要恢复的页冲掉
  const cur = activePageId.value;
  if (cur && pages.value.some((p) => p.id === cur && !p.deletedAt)) return;
  const live = pages.value.find((p) => !p.deletedAt) || pages.value[0];
  if (live) { activePageId.value = live.id; window.history.replaceState(null, '', `#${live.id}`); }
});

onUnmounted(() => {
  closeSync();
  detachYjsDualWrite();   // P2 Phase A：开关关闭时是 no-op
  detachYjsCutover();     // P2 Phase B：开关关闭时是 no-op
  window.removeEventListener('resize', updateIsMobile);
  document.removeEventListener('touchstart', onSwipeBackStart, {capture: true} as EventListenerOptions);
  document.removeEventListener('touchend', onSwipeBackEnd, {capture: true} as EventListenerOptions);
  document.removeEventListener('touchcancel', onSwipeBackEnd, {capture: true} as EventListenerOptions);
});

// === Sidebar 树状逻辑 ===
// 墓碑页（deletedAt 非空）从侧边栏隐藏：用户删除后在 UI 上立即消失，
// 但墓碑仍保留在 pages 数组里随同步上推，待其它端消化后再从本地彻底移除。
// 最近访问（Notion 的 Recent）：本机即时落 localStorage（离线可用），
// 同时通过 Session 通道跨设备接力；不参与文档 LWW，也不会触发整页重推。
const RECENT_PAGES_KEY = 'nexus_recent_pages';
const RECENT_PAGES_MAX = 12;
const recentPageIds = ref<string[]>([]);
const loadRecentPages = () => {
  try {
    const arr = JSON.parse(localStorage.getItem(RECENT_PAGES_KEY) || '[]');
    recentPageIds.value = Array.isArray(arr) ? arr.filter((x) => typeof x === 'string') : [];
  } catch { recentPageIds.value = []; }
};
const rememberRecentPage = (id: string) => {
  const next = [id, ...recentPageIds.value.filter((x) => x !== id)].slice(0, RECENT_PAGES_MAX);
  recentPageIds.value = next;
  try { localStorage.setItem(RECENT_PAGES_KEY, JSON.stringify(next)); } catch { /* ignore */ }
  reportSession({ recentPageIds: next });
};
const recentPages = computed(() =>
  recentPageIds.value.map((id) => pages.value.find((p) => p.id === id && !p.deletedAt)).filter((p): p is Page => !!p)
);

// === 会话接力应用口 ===
// 「最近访问」始终随远端刷新（取并集，远端顺序优先）；「当前文档」只在冷启动
// 且用户尚未显式选页时恢复一次，之后所有 SESSION_STATE 都不再抢本机屏幕。
const applyRemoteSession = (s: SessionState) => {
  const remoteRecent = (s.recentPageIds ?? []).filter((id) => typeof id === 'string').slice(0, RECENT_PAGES_MAX);
  if (remoteRecent.length) {
    const merged = [...remoteRecent, ...recentPageIds.value.filter((id) => !remoteRecent.includes(id))]
      .slice(0, RECENT_PAGES_MAX);
    recentPageIds.value = merged;
    try { localStorage.setItem(RECENT_PAGES_KEY, JSON.stringify(merged)); } catch { /* ignore */ }
  }
  if (!sessionRestorePending) return;
  sessionRestorePending = false;   // 只消费一次，避免后续广播反复跳页
  const target = s.activePageId;
  if (!target) return;
  const restore = (): boolean => {
    if (!pages.value.find((p) => p.id === target && !p.deletedAt)) return false;
    activePageId.value = target;
    window.history.replaceState(null, '', `#${target}`);
    return true;
  };
  if (restore()) return;
  // 目标页可能还在 INITIAL_SYNC 路上：等它到达再恢复，最多等 20s。
  const stop = watch(pages, () => { if (restore()) stop(); }, { flush: 'post' });
  setTimeout(() => stop(), 20000);
};
const consumeSession = (s: SessionState) => {
  if (!sessionReady) { pendingSession = s; return; }
  applyRemoteSession(s);
};
watch(sessionState, (s) => { if (s) consumeSession(s); }, { immediate: true });
const favoritePages = computed(() => pages.value.filter(p => p.isFavorite && !p.deletedAt));
// 回收站：已打墓碑的页面，按删除时间倒序（最新删除在上）
const trashedPages = computed(() => pages.value.filter(p => p.deletedAt).sort((a, b) => (b.deletedAt || 0) - (a.deletedAt || 0)));
// 模板页：从侧边栏树隐藏，收进「模板」区
const templatePages = computed(() => pages.value.filter(p => p.isTemplate && !p.deletedAt));
// 后端页的 parentId 可能是显式 null 或干脆缺省字段（前端解析为 undefined），
// 两者都代表「根页面」。用宽松的假值判断，避免 undefined 的根页被侧边栏遗漏。
const getChildren = (parentId: string | null) =>
  pages.value.filter(p => (parentId ? p.parentId === parentId : !p.parentId) && !p.deletedAt && !p.isTemplate);
const hasChildren = (id: string) => pages.value.some(p => p.parentId === id && !p.deletedAt);
const buildTree = (parentId: string | null, depth: number): any[] => {
  let result: any[] = [];
  for (const child of getChildren(parentId)) {
    result.push({ ...child, depth, hasChildren: hasChildren(child.id) });
    if (child.isExpanded) result = result.concat(buildTree(child.id, depth + 1));
  }
  return result;
};
const visiblePages = computed(() => buildTree(null, 0));
const activePageBreadcrumbs = computed(() => {
   const breadcrumbs = []; let current = activePage.value;
   while (current) { breadcrumbs.unshift(current); current = pages.value.find(p => p.id === current?.parentId); }
   return breadcrumbs;
});

const createPage = (parentId: string | null = null) => {
  const newId = newPageId();
  // 新建页面默认给一个随机图标：移动端改图标要弹选择器（会被软键盘打断），
  // 默认随机可让绝大多数情况下「根本不用去改图标」。用户仍可随时自定义。
  pages.value.push({ id: newId, title: '', icon: randomEmoji(), tasks: [{ id: newBlockId(), type: 'text', content: '', completed: false, indentLevel: 0 }], parentId, isFavorite: false, isExpanded: true });
  // 维护页面顺序链：新页加入后重写同父级 prevId 链（与块级 writePrevIds 同思路）
  pages.value.splice(0, pages.value.length, ...writePagePrevIds(pages.value));
  if (parentId) { const parent = pages.value.find(p => p.id === parentId); if (parent) parent.isExpanded = true; }
  activePageId.value = newId;
  // 统一走 markDirty → CLIENT_UPDATE。原先同时调 REST POST /pages，
  // 服务端会先落库一份「尚未打戳、空标题」的快照并覆盖客户端时间戳，
  // 与紧随其后的 WS 结构推送形成无协调双写，另一端合并时新页被判为旧数据。
  markDirty(newId);
  // Notion：新建页面后光标自动落在标题，方便直接命名
  focusTitle();
};
const toggleFavorite = (id: string) => { const p = pages.value.find(p => p.id === id); if (p) p.isFavorite = !p.isFavorite; };
const toggleExpand = (id: string) => { const p = pages.value.find(p => p.id === id); if (p) p.isExpanded = !p.isExpanded; };
// 阶段一：删除改为**墓碑**，不再真删数组元素。
// 原因：直接 filter 移除 + REST DELETE 会让「已删页」在同步时被远端的下一次
// CLIENT_UPDATE 推回来「复活」——因为服务端原本保留自己独有的页、且 DELETE 不广播。
// 现在给页打 deletedAt 戳，留在 pages 数组里随全量上推：服务端 _merge_pages 按 LWW
// 保留墓碑并广播给其它端；其它端的 mergePages 检测到墓碑会剔除本地副本。
// 侧边栏渲染时过滤掉墓碑页，用户无感；墓碑页直到被所有端同步消化后自然不再可见。
const deletePage = (id: string) => {
   const idsToDelete = new Set([id]); let currentSize = 0;
   while(idsToDelete.size > currentSize) {
       currentSize = idsToDelete.size;
       pages.value.forEach(p => { if (p.parentId && idsToDelete.has(p.parentId)) idsToDelete.add(p.id); });
   }
   const now = Date.now();
   for (const p of pages.value) {
     if (idsToDelete.has(p.id)) p.deletedAt = now;
   }
   // 切换到第一个未删除的页（墓碑页从 UI 隐藏，但保留在数组中供同步）
   const alive = pages.value.filter((p) => !p.deletedAt);
   if (!alive.find(p => p.id === activePageId.value)) activePageId.value = alive[0]?.id || '';
   // 变更经 watch -> stampUpdated + persistPages 上推（携带 deletedAt），无需单独调 REST DELETE
};

// === 页面「⋯」选项菜单（对齐 Notion：收藏 / 拷贝链接 / 创建副本 / 重命名 / 新标签页打开 / 删除） ===
const sidebarMenu = ref<{ id: string; x: number; y: number; flipUp: boolean } | null>(null);
const sidebarMenuPage = computed(() => (sidebarMenu.value ? pages.value.find((p) => p.id === sidebarMenu.value!.id) ?? null : null));
const sidebarMenuStyle = computed(() => {
  const m = sidebarMenu.value;
  if (!m) return {};
  const vw = typeof window !== 'undefined' ? window.innerWidth : 1024;
  const left = Math.max(8, Math.min(m.x, vw - 244));
  return { left: left + 'px', top: m.y + 'px', transform: m.flipUp ? 'translateY(-100%)' : 'none' };
});
const openSidebarMenu = (id: string, e: MouseEvent) => {
  e.stopPropagation();
  const r = (e.currentTarget as HTMLElement).getBoundingClientRect();
  const flipUp = r.bottom + 320 > window.innerHeight;
  sidebarMenu.value = { id, x: r.right - 236, y: flipUp ? r.top - 6 : r.bottom + 4, flipUp };
};
const closeSidebarMenu = () => { sidebarMenu.value = null; };
// 页面深链：与全局 hash 路由一致（刷新即可直达该页）
const pageShareLink = (id: string) => `${window.location.origin}${window.location.pathname}#${id}`;

// 行内重命名（Notion：直接在侧栏改名，Enter 提交 / Esc 取消 / 失焦提交）
const renamingPageId = ref<string | null>(null);
const renameDraft = ref('');
const startPageRename = (id: string) => {
  const p = pages.value.find((x) => x.id === id);
  if (!p) return;
  renamingPageId.value = id;
  renameDraft.value = p.title || '';
  nextTick(() => {
    const el = document.querySelector<HTMLInputElement>('.page-rename-input');
    if (el) { el.focus(); el.select(); }
  });
};
const commitRename = () => {
  const id = renamingPageId.value;
  if (!id) return;
  const p = pages.value.find((x) => x.id === id);
  if (p) {
    const v = renameDraft.value.trim();
    if (p.title !== v) { p.title = v; p.updatedAt = Date.now(); markDirty(id); }
  }
  renamingPageId.value = null;
};
const cancelRename = () => { renamingPageId.value = null; };

// 创建副本：整页深拷贝（新块 id、剔除墓碑），挂到同一父级下并跳转
const duplicatePage = (id: string) => {
  const src = pages.value.find((p) => p.id === id && !p.deletedAt);
  if (!src) return;
  const nid = newPageId();
  const now = Date.now();
  const cloneTasks = (src.tasks || [])
    .filter((t) => !t.deletedAt)
    .map((t) => {
      const c = JSON.parse(JSON.stringify(t)) as Task;
      c.id = newBlockId();
      c.updatedAt = now;
      c.deletedAt = undefined;
      c.prevId = null;
      return c;
    });
  pages.value.push({
    id: nid,
    title: `${src.title || '无标题'} 副本`,
    icon: src.icon,
    cover: src.cover,
    coverPos: src.coverPos,
    coverMeta: src.coverMeta,
    tasks: cloneTasks.length ? cloneTasks : [{ id: newBlockId(), type: 'text', content: '', completed: false, indentLevel: 0 }],
    parentId: src.parentId,
    isFavorite: false,
    isExpanded: true,
    updatedAt: now,
  });
  pages.value.splice(0, pages.value.length, ...writePagePrevIds(pages.value));
  markDirty(nid);
  selectPage(nid);
  flashDataMsg('已创建副本');
};

const menuToggleFavorite = () => {
  if (!sidebarMenu.value) return;
  toggleFavorite(sidebarMenu.value.id);
  closeSidebarMenu();
};
const menuCopyLink = async () => {
  if (!sidebarMenu.value) return;
  const link = pageShareLink(sidebarMenu.value.id);
  try {
    await navigator.clipboard.writeText(link);
    flashDataMsg('已复制页面链接');
  } catch {
    flashDataMsg('复制失败：' + link);
  }
  closeSidebarMenu();
};
const menuOpenNewTab = () => {
  if (!sidebarMenu.value) return;
  window.open(pageShareLink(sidebarMenu.value.id), '_blank', 'noopener');
  closeSidebarMenu();
};
const menuDuplicate = () => {
  if (sidebarMenu.value) duplicatePage(sidebarMenu.value.id);
  closeSidebarMenu();
};
const menuRename = () => {
  if (sidebarMenu.value) startPageRename(sidebarMenu.value.id);
  closeSidebarMenu();
};
const menuTrash = () => {
  if (sidebarMenu.value) deletePage(sidebarMenu.value.id);
  closeSidebarMenu();
};

// === 回收站（配合墓碑删除：可恢复 / 彻底删除） ===
const trashOpen = ref(false);
const openTrash = () => { trashOpen.value = true; };
const closeTrash = () => { trashOpen.value = false; };

// 恢复：清墓碑戳（stampUpdated 已把 deletedAt 纳入指纹，会自动上推给其它端）。
// 若其父页仍在回收站里，则提到根，避免恢复后父不存在。
const restorePage = (id: string) => {
  const p = pages.value.find((x) => x.id === id);
  if (!p) return;
  if (p.parentId) {
    const parent = pages.value.find((x) => x.id === p.parentId);
    if (!parent || parent.deletedAt) p.parentId = null;
  }
  delete p.deletedAt;
};

// 递归收集某页及其所有子孙页 id
const collectSubtree = (id: string): string[] => {
  const out = [id];
  for (const p of pages.value) if (p.parentId === id) out.push(...collectSubtree(p.id));
  return out;
};

// 彻底删除：从本地数组真删（墓碑此前已上推，其它端会各自消化）
const purgePages = (ids: string[]) => {
  const toDelete = new Set<string>();
  for (const id of ids) for (const x of collectSubtree(id)) toDelete.add(x);
  pages.value = pages.value.filter((p) => !toDelete.has(p.id));
  if (toDelete.has(activePageId.value)) {
    const alive = pages.value.find((p) => !p.deletedAt) || pages.value[0];
    activePageId.value = alive?.id || '';
  }
};
const purgePage = (id: string) => purgePages([id]);
const emptyTrash = () => purgePages(trashedPages.value.map((p) => p.id));

// === 模板 ===
// 把当前页存为模板（从侧边栏树隐藏，进「模板」区；isTemplate 已纳入 pageFingerprint，会自动上推）
const saveAsTemplate = () => {
  if (activePage.value) activePage.value.isTemplate = true;
};
const unmakeTemplate = (id: string) => {
  const p = pages.value.find((x) => x.id === id);
  if (p) p.isTemplate = false;
};
// 用模板新建一个副本页面（深拷贝内容、生成新 id、重建 prevId 链），并跳转过去
const createFromTemplate = (tplId: string) => {
  const tpl = pages.value.find((x) => x.id === tplId);
  if (!tpl) return;
  const newTasks = (tpl.tasks ?? []).map((t) => ({ ...t, id: newBlockId(), prevId: null as string | null }));
  newTasks.forEach((t, i) => { t.prevId = i === 0 ? null : newTasks[i - 1].id; });
  const newId = newPageId();
  pages.value.push({
    id: newId,
    title: tpl.title || '无标题',
    tasks: newTasks,
    parentId: null,
    isFavorite: false,
    isExpanded: true,
    icon: tpl.icon,
    cover: tpl.cover,
    coverPos: tpl.coverPos,
    isTemplate: false,
  });
  markDirty(newId);
  selectPage(newId);
};

// === 核心状态与 Refs ===
const inputRefs = ref<Record<string, HTMLElement>>({});

// 「DOM 即真相」保护：Android WebView 上 focus / composition 事件并不可靠（IME 可能
// 在未派发 focus 时就建立 InputConnection，也可能不派发 compositionstart）。此前依赖
// 事件的守卫会失效，组词期间一旦发生「数据 → DOM」反向回写，IME 的 composing span
// 被整段替换，表现为「能删不能输 / 候选词上不了屏」。改用「最近一次输入时间戳」判定，
// 按块 id 只保护刚被输入的那一块，切页与远端更新其它块不受影响。
const DOM_EDIT_GUARD_MS = 1200;
let lastDomEditAt = 0;
let lastEditedBlockId: string | null = null;
// 触摸点选记录的块：focus 事件不派发时，仍能知道光标落在哪个块（遮挡归位用）
let lastTouchedBlockId: string | null = null;
const isDomEditing = (blockId: string) =>
  Date.now() - lastDomEditAt < DOM_EDIT_GUARD_MS && lastEditedBlockId === blockId;
const setInputRef = (el: any, task: any) => {
  if (el) {
    inputRefs.value[task.id] = el;
    // 元素挂载/复用时立即回填内容。切换页签时旧块卸载、新块创建，此回调必被调用，
    // 可确定性地把 task.content 写入 DOM，避免依赖下方 watch 的 nextTick 竞态导致
    // contenteditable 偶尔显示为空（只剩占位符），即「切换页签内容消失、刷新恢复」的 bug。
    // 直接接收 task 对象，避免每次 ref 回调都做 O(n) 的 tasks.find——1418 块下重渲染会变成 O(n²)，
    // 这是点击/交互钝滞的主因之一。
    // 该块正聚焦（用户正在编辑/点击）时绝不重写 innerHTML：否则浏览器刚在点击处放好的光标
    // 会被整段 HTML 重置换走，表现为「点击后光标不实时出现 / 迟钝」。仅在未聚焦且内容确有差异时回填。
    // 数据模型为空但 DOM 残留了触发前缀（如 [] ）：这是快捷键转换后的残留，与「用户真实输入」
    // 无关（真实输入时 content 已同步为非空）。直接清空、不依赖下方聚焦守卫——否则残留会滞留
    // 到失焦。覆盖 IME 迟到插入 / 虚拟化重挂等时序，确保任意一次渲染都清掉残留。
    if (task && task.content === '' && el.innerHTML !== '') {
      el.innerHTML = '';
      return;
    }
    if (task && EDITABLE_TYPES.includes(task.type) && el.innerHTML !== task.content
        && document.activeElement !== el && editingBlockId.value !== task.id
        && !isDomEditing(task.id)) {
      el.innerHTML = task.content;
    }
  } else {
    delete inputRefs.value[task.id];
  }
};
const focusConfig = ref<{ id: string | null, pos: any }>({ id: null, pos: null });
// 当前获得焦点的文本块（用于对齐 Notion：占位提示只在聚焦/悬停时出现）
const focusedTaskId = ref<string | null>(null);
// 正在编辑的块 id（由 focus/blur 维护）。Android WebView 下软键盘/IME 接管期间
// document.activeElement 可能短时不是 contenteditable，单靠它守卫会误判，
// 把正在输入的块 innerHTML 整段重写 → 字符被吞。这里用显式标志做第二道防线。
const editingBlockId = ref<string | null>(null);
const onBlockFocus = (id: string) => {
  // 阅读模式：任何非用户点击带来的聚焦（WebView 自动聚焦 / 残余焦点 / 程序化 focus）
  // 都立即交还，不落光标、不弹键盘、不显示编辑工具条。
  if (readingMode.value) {
    const ae = document.activeElement as HTMLElement | null;
    if (ae?.isContentEditable) ae.blur();
    window.getSelection()?.removeAllRanges();
    hideFormatToolbar();
    return;
  }
  focusedTaskId.value = id;
  editingBlockId.value = id;
  setFocusConfig(id, null);
  // 触屏：光标入块立刻显示键盘上方常驻工具条（selectionchange 有时晚于 focus 派发）
  if (isCoarsePointer.value) showFormatToolbarForSelection();
};
const onBlockBlur = () => {
  activeSlashTaskId.value = null;
  focusedTaskId.value = null;
  // 组词（composition）期间的瞬时 blur（Android 输入法常见）不释放编辑标记，
  // 否则 syncDomFromTasks/setInputRef 会误判为「已离开块」而回写 innerHTML 吞掉输入。
  if (isComposing.value) return;
  // 触屏：真正离开编辑器后收起常驻工具条；切到另一块时 nextTick 后焦点已在新块，不收。
  if (isCoarsePointer.value) {
    nextTick(() => {
      const ae = document.activeElement as HTMLElement | null;
      if (!ae?.closest?.('.ce-block')) hideFormatToolbar();
    });
  }
  // 延迟释放且只清自己：切块时 blur/focus 同一 tick，别把新块的 id 清掉
  const id = editingBlockId.value;
  nextTick(() => { if (editingBlockId.value === id) editingBlockId.value = null; });
};
// 选中文本后的浮动格式工具栏
const formatToolbar = ref({ visible: false, x: 0, y: 0 });
const hideFormatToolbar = () => { formatToolbar.value.visible = false; colorPanel.value = null; };

/**
 * 按当前 DOM 选区显示浮动格式工具栏（桌面 mouseup 与触屏 selectionchange 共用）。
 *
 * 为什么需要它：安卓 WebView 长按选词由系统建立 DOM Selection 并弹出原生
 * ActionMode（复制/全选/分享），全程不派发 mouseup —— 旧逻辑只在 mouseup 里
 * 显示工具栏，于是手机上选中文字后完全没有「可编辑」入口（加粗/斜体/链接/颜色）。
 * 改为监听 selectionchange 后，触屏下只要光标落在 .ce-block 内就常驻同一套工具栏
 * （片选与折叠光标共用），与 Notion Android 键盘上方工具条一致；
 * formatToolbarStyle 在触屏会把它吸到底部并放大触摸目标。桌面仍只在非空选区浮出。
 *
 * 只接管 .ce-block 内的选区：标题输入框、设置面板、其它输入框仍交给系统处理。
 */
const showFormatToolbarForSelection = (): boolean => {
  if (readingMode.value) return false;
  // 触屏（手机）：Notion Android 形态——只要光标落在内容块里，键盘上方就常驻一条
  // 工具栏（加粗/斜体/变类型…），不再要求先长按选中文字。片选与折叠光标共用同一条，
  // 触屏样式吸底，不依赖选区矩形。仅接管 .ce-block：标题、设置面板等仍交给系统。
  if (isCoarsePointer.value) {
    const sel = window.getSelection();
    const node = sel?.focusNode ?? sel?.anchorNode;
    const fromSel = node
      ? (node.nodeType === 3 ? node.parentElement : node as HTMLElement)?.closest('.ce-block')
      : null;
    const ae = document.activeElement as HTMLElement | null;
    const fromFocus = ae?.isContentEditable ? ae.closest('.ce-block') : null;
    if (!fromSel && !fromFocus) return false;
    // 值未变就不写 ref：输入 / selectionchange 高频触发，避免每次击键都重渲染工具条
    const t = formatToolbar.value;
    if (!(t.visible && t.x === 0 && t.y === 0)) {
      formatToolbar.value = { visible: true, x: 0, y: 0 };
    }
    return true;
  }
  // 桌面：仅在 .ce-block 内出现非空选区时浮在选区上/下方（原逻辑一像素不变）
  if (!hasTextSelection()) return false;
  const range = window.getSelection()?.getRangeAt(0);
  if (!range) return false;
  const node = range.startContainer;
  const el = (node.nodeType === 3 ? node.parentElement : node as HTMLElement) as HTMLElement | null;
  if (!el?.closest('.ce-block')) return false;
  const rect = range.getBoundingClientRect();
  if (!rect.width && !rect.height) return false;
  const above = rect.top > 48;
  formatToolbar.value = {
    visible: true,
    x: Math.max(8, Math.round(rect.left)),
    y: Math.round(above ? rect.top - 40 : rect.bottom + 8),
  };
  return true;
};

// 移动端输入环境（第二期）：软键盘遮挡高度 + 是否触屏
const { keyboardInset, keyboardVisible, visualHeight, visualOffsetTop, isCoarsePointer } = useMobileInput();
/**
 * 触屏工具条显示闸门：键盘收起后不再常驻（用户反馈的问题），片选时仍保留以便复制。
 * keyboardVisible 由 visualViewport 高度差驱动 —— 现代 Android WebView 布局视口随
 * 键盘一起收缩，keyboardInset 恒为 0，无法据此判断键盘是否弹出。
 * 定位的 bottom 仍用 keyboardInset（收缩时 0 即贴在键盘上沿），配合 CSS 过渡消除弹跳。
 */
const toolbarActive = computed(() => {
  if (readingMode.value) return false;
  if (!isCoarsePointer.value) return true;
  return keyboardVisible.value || hasTextSelection();
});

/**
 * 触屏浮层的统一几何：所有 bottom sheet / 全屏浮层共用，完全由 visualViewport 驱动。
 *
 * 设计前提（用户点了光标 → 键盘弹出 / 没点光标 → 键盘收起，两种状态都要完整显示）：
 * - 不能用 CSS vh：移动端 100vh 是「最大视口」，键盘弹出时不收缩，底部面板会被键盘裁掉。
 * - bottom 用 keyboardInset：Android 布局视口随键盘收缩时它恒为 0（贴可视区底部），
 *   iOS / 旧 WebView 布局视口不收缩时它是键盘真实高度（把面板顶到键盘上沿）。
 * - maxHeight 用 visualHeight（可视视口真实高度）：键盘弹出时自动变小，面板完整可见且
 *   内部可滚动；键盘收起后自动变大。visualViewport.resize 持续更新，键盘动画期间跟随。
 * - 不主动 blur 光标 / 收键盘：面板里的「更多格式」仍要 execCommand 作用于原选区，
 *   强行收键盘会让这些命令失效，也会造成键盘闪退。
 */
const SHEET_GAP_PX = 8;
const availableHeight = computed(() => visualHeight.value || window.innerHeight);
/** 底部面板：贴在键盘（或屏幕）上沿之上，高度不超过可视区 */
const sheetOverlayStyle = computed(() => ({
  bottom: `calc(${keyboardInset.value}px + env(safe-area-inset-bottom, 0px) + ${SHEET_GAP_PX}px)`,
  maxHeight: `${Math.max(180, Math.round(availableHeight.value - SHEET_GAP_PX * 2))}px`,
}));
/** 全屏浮层（搜索 / 链接弹窗）：上下边界正好夹住可视区，内容居中于可视区而非整屏 */
const fullOverlayStyle = computed(() => ({
  top: `${visualOffsetTop.value}px`,
  bottom: `calc(${keyboardInset.value}px + env(safe-area-inset-bottom, 0px))`,
}));
/** 面板内部的长列表同样不能用 vh，按可视区比例给上限 */
const sheetListStyle = computed(() => ({
  maxHeight: `${Math.max(120, Math.round(availableHeight.value * 0.4))}px`,
}));

/**
 * 格式按钮的真实开关态与瞬时按压反馈。
 * 触屏 WebView 的 :hover / :active 会粘滞，且 @pointerdown.prevent 抑制了合成
 * mouseup/click，浏览器没有机会清掉按下态 —— 表现就是「点过之后按钮都显示被按下」。
 * 因此不再依赖伪类：开关态用 queryCommandState 显式计算，按压态由 JS 定时器 180ms
 * 后清除，同一时刻只有一个按钮亮起。
 */
const FORMAT_CMDS = ['bold', 'italic', 'underline', 'strikeThrough'] as const;
const activeFormats = ref<Record<string, boolean>>({});
const pressedFormat = ref<string | null>(null);
let pressedFormatTimer = 0;
const refreshFormatStates = () => {
  if (typeof document.queryCommandState !== 'function') return;
  const next: Record<string, boolean> = {};
  for (const cmd of FORMAT_CMDS) {
    try { next[cmd] = document.queryCommandState(cmd); } catch { next[cmd] = false; }
  }
  const cur = activeFormats.value;
  // 值未变就不写 ref：selectionchange 在输入时高频触发，避免每次击键重渲染工具条
  if (FORMAT_CMDS.every((c) => !!cur[c] === next[c])) return;
  activeFormats.value = next;
};
const onFormatPress = (cmd: string) => {
  pressedFormat.value = cmd;
  window.clearTimeout(pressedFormatTimer);
  pressedFormatTimer = window.setTimeout(() => { pressedFormat.value = null; }, 180);
  execFormat(cmd);
  refreshFormatStates();
};

// 软键盘遮挡：现代 Android WebView 布局视口随键盘收缩，keyboardInset 恒为 0，
// 因此不能靠它判定键盘弹出；改由 visualViewport / window 的 resize 事件驱动。
// 按「当前光标块的真实 DOM 位置」只补必要的滚动量，把它推到键盘上沿之上，
// 且仅在确实被遮挡时滚，绝不打扰用户主动上滑查看内容。
const resolveCaretBlock = (): HTMLElement | null => {
  const byId = editingBlockId.value || lastEditedBlockId || lastTouchedBlockId;
  if (byId && inputRefs.value[byId]) return inputRefs.value[byId];
  const ae = document.activeElement as HTMLElement | null;
  if (ae?.classList?.contains('ce-block')) return ae;
  const node = window.getSelection()?.focusNode;
  const el = node ? (node.nodeType === 3 ? node.parentElement : node as HTMLElement) : null;
  return (el?.closest('.ce-block') as HTMLElement | null) ?? null;
};
const ensureCaretVisible = () => {
  const main = scrollEl.value;
  if (!main) return;
  const vv = window.visualViewport;
  // 100dvh / adjustResize 下 visualViewport 底部即键盘上沿
  const vvBottom = vv ? vv.offsetTop + vv.height : window.innerHeight;
  const visibleBottom = Math.min(main.getBoundingClientRect().bottom, vvBottom);
  const SAFE = 28;   // 光标 / 选区与键盘上沿之间留一点余量

  // 片选：以「选区 focus 端所在行」为准。用户正在拖动的那一端连同选中文字
  // 必须露在键盘之上，否则只能在键盘后面盲选。跨块选区 getClientRects() 按行
  // 返回多个矩形；正向选区 focus 在末行、反向选区 focus 在首行。
  let rect: DOMRect | null = null;
  const sel = window.getSelection();
  if (sel && sel.rangeCount > 0) {
    const range = sel.getRangeAt(0);
    if (!sel.isCollapsed) {
      const rects = range.getClientRects();
      if (rects.length) {
        const forward = sel.anchorNode === range.startContainer && sel.anchorOffset === range.startOffset;
        rect = forward ? rects[rects.length - 1] : rects[0];
      }
    }
    if (!rect) rect = range.getBoundingClientRect();
  }
  // 折叠光标 / 拿不到选区矩形时退回「当前编辑块」的整体矩形
  if (!rect || (!rect.width && !rect.height)) {
    const block = resolveCaretBlock();
    if (block) rect = block.getBoundingClientRect();
  }
  if (!rect) return;
  // 只在「被键盘遮挡」时补必要的滚动量；不处理上方越界，
  // 否则用户主动上滑查看内容时会被强行拉回，破坏阅读手势。
  if (rect.bottom > visibleBottom - SAFE) {
    main.scrollTop += Math.ceil(rect.bottom - visibleBottom + SAFE);
  }
};
let caretIntoViewRaf: number | null = null;
// 用函数声明（可提升）：selectionchange 的 onMounted 回调位于本声明之前，
// 写成 const 箭头会触发 TS2448「声明前使用」。
function scheduleCaretIntoView() {
  if (caretIntoViewRaf != null) return;
  caretIntoViewRaf = requestAnimationFrame(() => {
    caretIntoViewRaf = null;
    ensureCaretVisible();
  });
}
onMounted(() => {
  window.visualViewport?.addEventListener('resize', scheduleCaretIntoView);
  window.visualViewport?.addEventListener('scroll', scheduleCaretIntoView);
  window.addEventListener('resize', scheduleCaretIntoView);
});
onUnmounted(() => {
  window.visualViewport?.removeEventListener('resize', scheduleCaretIntoView);
  window.visualViewport?.removeEventListener('scroll', scheduleCaretIntoView);
  window.removeEventListener('resize', scheduleCaretIntoView);
  if (caretIntoViewRaf != null) cancelAnimationFrame(caretIntoViewRaf);
});

/**
 * 格式工具栏定位：
 * - 触屏：吸底（贴在键盘/屏幕底部之上居中）。跟随选区浮动的方案在手机上必然被键盘吞掉，
 *   Notion 移动端同样是键盘上方工具条。
 * - 桌面：维持原「浮在选区上方/下方」的行为，一像素不变。
 */
const formatToolbarStyle = computed(() => {
  if (isCoarsePointer.value) {
    return {
      bottom: `calc(${keyboardInset.value}px + env(safe-area-inset-bottom, 0px) + 8px)`,
      left: '0px',
      right: '0px',
      marginLeft: 'auto',
      marginRight: 'auto',
      width: 'fit-content',
    };
  }
  return { top: `${formatToolbar.value.y}px`, left: `${formatToolbar.value.x}px` };
});
// 文本颜色 / 背景高亮（对齐 Notion 的 /color 与 /blue background）
const colorPanel = ref<'text' | 'bg' | null>(null);
const colorPalette = [
  { label: '青', value: '#00f0ff' }, { label: '琥珀', value: '#ffb000' }, { label: '红', value: '#ff2a2a' },
  { label: '绿', value: '#3ddc84' }, { label: '紫', value: '#a78bfa' }, { label: '灰', value: '#6b7280' },
];
const applyColor = (value: string) => {
  const isText = colorPanel.value === 'text';
  // execCommand 前必须先让 contenteditable 进入编辑态，且 styleWithCSS 打开才能写出 <span style>
  document.execCommand('styleWithCSS', false, 'true');
  document.execCommand(isText ? 'foreColor' : 'hiliteColor', false, value === 'transparent' ? 'transparent' : value);
  colorPanel.value = null;
  const sel = window.getSelection();
  const n = sel?.anchorNode;
  const el = ((n && n.nodeType === 3 ? n.parentElement : n as HTMLElement) ?? null)?.closest('.ce-block') as HTMLElement | null;
  if (el?.dataset.taskId) updateTask(el.dataset.taskId, { content: el.innerHTML });
};
// === 链接弹窗 ===
// 为什么不用 window.prompt：
// 1) 原生 prompt 会强制抢焦点，确认后选区已丢，createLink 找不到目标，链接创建失败或错位；
// 2) 在 WebView（Capacitor / Tauri）中 prompt 表现不一致，部分环境直接不弹；
// 3) 观感与整体工业风割裂。
// 关键实现点：打开时把 Range 克隆保存，确认时先恢复选区再 execCommand。
const linkInputRef = ref<HTMLInputElement | null>(null);
// editEl 非空 = 编辑已有链接；为空 = 由选区新建链接
const linkDialog = ref<{ visible: boolean; url: string; selectedText: string; editEl: HTMLAnchorElement | null }>({ visible: false, url: '', selectedText: '', editEl: null });
let savedLinkRange: Range | null = null;

// 无协议时补 https://，避免生成相对链接
const normalizeHref = (raw: string): string =>
  /^[a-z][a-z0-9+.-]*:\/\//i.test(raw) || raw.startsWith('/') || raw.startsWith('#') ? raw : `https://${raw}`;

const openLinkDialog = () => {
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0 || sel.isCollapsed) return;
  savedLinkRange = sel.getRangeAt(0).cloneRange();
  linkDialog.value = { visible: true, url: '', selectedText: sel.toString().slice(0, 40), editEl: null };
  nextTick(() => linkInputRef.value?.focus());
};
// 从 hover 气泡「编辑」进入：预填当前链接的 href，确认时就地更新而非新建
const openEditLinkDialog = (el: HTMLAnchorElement) => {
  linkDialog.value = { visible: true, url: el.getAttribute('href') || '', selectedText: (el.textContent || '').trim(), editEl: el };
  nextTick(() => linkInputRef.value?.focus());
};
const closeLinkDialog = () => {
  linkDialog.value.visible = false;
  savedLinkRange = null;
  // 触屏：链接弹窗关闭后键盘工具条应自动回来（visible 保留，由 toolbarActive 决定显隐）；
  // 桌面工具条仍跟随选区，沿用原有收起行为。
  if (!isCoarsePointer.value) hideFormatToolbar();
};
const confirmLink = () => {
  const raw = linkDialog.value.url.trim();
  const editEl = linkDialog.value.editEl;
  if (!raw || (!editEl && !savedLinkRange)) { closeLinkDialog(); return; }
  const href = normalizeHref(raw);

  // 编辑已有链接：就地更新该 <a>，不再新建
  if (editEl) {
    const external = /^https?:\/\//i.test(href) || (href.startsWith('/') && !href.startsWith('#'));
    if (external) {
      // 改成外链：去掉页内标记，补上新标签打开所需的属性
      editEl.removeAttribute('data-page-id');
      editEl.setAttribute('target', '_blank');
      editEl.setAttribute('rel', 'noopener noreferrer');
    }
    editEl.setAttribute('href', href);
    const blockEl = editEl.closest('.ce-block') as HTMLElement | null;
    if (blockEl?.dataset.taskId) updateTask(blockEl.dataset.taskId, { content: blockEl.innerHTML });
    closeLinkDialog();
    return;
  }

  // 由选区新建链接（原有逻辑）
  const sel = window.getSelection();
  if (sel) { sel.removeAllRanges(); sel.addRange(savedLinkRange!); }
  document.execCommand('createLink', false, href);

  // 同步回数据模型
  const n = sel?.anchorNode;
  const blockEl = ((n && n.nodeType === 3 ? n.parentElement : n as HTMLElement) ?? null)?.closest('.ce-block') as HTMLElement | null;
  if (blockEl) {
    // execCommand 只给裸 <a href>，补上 target/rel：导出、分享、以及将来
    // 任何脱离本组件的渲染都能保持「新标签打开 + 防 tabnabbing」。
    for (const a of Array.from(blockEl.querySelectorAll(`a[href="${href.replace(/"/g, '\\"')}"]`))) {
      a.setAttribute('target', '_blank');
      a.setAttribute('rel', 'noopener noreferrer');
    }
    if (blockEl.dataset.taskId) updateTask(blockEl.dataset.taskId, { content: blockEl.innerHTML });
  }
  closeLinkDialog();
};

const execFormat = (cmd: string) => {
  const blockFromSelection = () => {
    const sel = window.getSelection();
    const n = sel?.anchorNode;
    const start: HTMLElement | null = n ? (n.nodeType === 3 ? n.parentElement : n as HTMLElement) : null;
    return (start?.closest('.ce-block') as HTMLElement | null) ?? null;
  };
  if (cmd === 'code') wrapInlineCode();
  else if (cmd === 'link') { openLinkDialog(); return; } // 交给弹窗处理
  else document.execCommand(cmd);
  const el = blockFromSelection();
  if (el?.dataset.taskId) updateTask(el.dataset.taskId, { content: el.innerHTML });
};

// 中文输入法（IME）组合态：组合期间一律不拦截按键，否则会吞掉候选词确认与换行
const isComposing = ref(false);
const onCompositionStart = () => { isComposing.value = true; };

// 触发文本归一化：中文输入法中文模式下标点默认全角（［］、【】、全角空格），
// 且 contenteditable 把空格存成不间断空格 \u00A0。先统一成半角 + 普通空格，
// 否则「［］ 」这类全角输入无法命中快捷键（这是待办残留的常见漏网原因）。
const FULLWIDTH_MAP: Record<string, string> = { '［': '[', '］': ']', '【': '[', '】': ']', '　': ' ' };
const normalizeTriggerText = (text: string): string =>
  text.replace(/[［］【】　]/g, (c) => FULLWIDTH_MAP[c] || c).replace(/\u00A0/g, ' ');

// 行首快捷键前缀 → 块类型（普通输入与 IME 组合提交共用同一张表）
const SHORTCUT_TRIGGER: Record<string, string> = {
  '[] ': 'todo', '# ': 'h1', '## ': 'h2', '### ': 'h3',
  '- ': 'bullet', '* ': 'bullet', '1. ': 'numbered',
  '--- ': 'divider', '> ': 'toggle', '" ': 'quote',
};

// 清除快捷键前缀残留：数据为空且 DOM 只剩纯前缀时清空。用 inputRefs 取最新元素，
// 避免虚拟滚动回收/复用传入的 target 后，仍指向已失效的旧元素（多块文档残留的根因）。
const clearResidualPrefix = (task: Task) => {
  const el = inputRefs.value[task.id];
  if (!el || !el.isConnected || task.content !== '') return;
  const t = normalizeTriggerText(el.textContent || '').trim();
  if (t && ['[]', '#', '##', '###', '-', '*', '1.', '---', '>', '"'].includes(t)) el.innerHTML = '';
};
// 快捷键转换（统一入口：普通 input 与 IME 组合提交都走它）。
// 数据已清空，但当前块处于编辑态，聚焦守卫会跳过「数据→DOM」回写，
// 必须主动清空 DOM，否则 [] / # / - 等前缀残留在输入框。
const runShortcut = (type: string, task: Task, target: HTMLElement | null) => {
  updateTask(task.id, { type, content: '', payload: makePayload(type) });
  // 立即清空当前可见目标；虚拟滚动可能随后回收/复用该元素，故再多次用最新元素(inputRefs)兜底
  if (target) target.innerHTML = '';
  // IME 组合提交的 DOM 落点可能晚于 input 事件，且无后续 input 补发；虚拟滚动窗口重算也可能
  // 在更晚的时机填入/复用出残留。分多个时间点复查（始终取最新元素），仅当数据仍为空、且
  // DOM 只剩前缀残留时才清，用户此刻已输入的新内容（数据非空 / DOM 非纯前缀）一律不动。
  [0, 30, 80, 160, 320].forEach((d) => setTimeout(() => clearResidualPrefix(task), d));
  activeSlashTaskId.value = null; slashQuery.value = '';
  if (EDITABLE_TYPES.includes(type)) setFocusConfig(task.id, 'start'); else focusAfterBlock(task.id);
};

const onCompositionEnd = (e: CompositionEvent, task: Task) => {
  isComposing.value = false;
  // 组合刚结束：DOM 已是组合最终文本。对齐普通输入路径跑一次快捷键检测，
  // 否则「[] +空格」经中文输入法组合提交时只更新数据、不触发 runShortcut，
  // 待办块会残留 [] 前缀（中文输入法场景专属，无 IME 的普通输入不受影响）。
  const target = e.currentTarget as HTMLElement;
  const text = normalizeTriggerText(target.textContent || '');
  const type = SHORTCUT_TRIGGER[text];
  if (type) { runShortcut(type, task, target); return; }
  // Android WebView：按 Enter 确认候选时 keydown 常仍带 isComposing=true 被守卫放行，
  // 浏览器随即在 contenteditable 里原生插入空 <div>/<br>；若不清理就写进 content，
  // 下次渲染会多出一个空行块（末尾行按 Enter 后「行 block 错乱」）。
  let html = target.innerHTML;
  if (/^<div><br><\/div>$/i.test(html) || /^<br>$/i.test(html)) {
    html = '';
    target.innerHTML = '';
  } else {
    // 去掉尾部因原生 Enter 追加的空行，但保留正文里的合法软换行
    html = html.replace(/(?:<div><br><\/div>|<br>)+$/i, '');
    if (html !== target.innerHTML) target.innerHTML = html;
  }
  updateTask(task.id, { content: html });
};
const actionMenuConfig = ref({ isOpen: false, x: 0, y: 0, taskId: '' });

// ===== 移动端 Notion 式编辑工具条 / 面板 =====
// 设计取舍：键盘条最左固定「+」；@ 提及、/ 命令、收键盘、常用块类型与块操作都收进
// 「+」底部面板，避免 44px 触摸目标把 412px 宽的工具条撑出屏幕。所有面板共用一组
// 状态，保证任意时刻只有一个浮层，且系统返回 / Esc / 点击外部行为一致。
const insertSheet = ref({ isOpen: false, blockId: '' });
const blockMenu = ref({ isOpen: false, blockId: '' });
const blockMoveOpen = ref({ isOpen: false, blockId: '' });
const pageMoveOpen = ref(false);
const searchSheetOpen = ref(false);
const searchInputRef = ref<HTMLInputElement | null>(null);
const anyMobileSheetOpen = computed(() =>
  insertSheet.value.isOpen || blockMenu.value.isOpen || blockMoveOpen.value.isOpen ||
  pageMoveOpen.value || searchSheetOpen.value
);
const closeMobileSheets = () => {
  insertSheet.value.isOpen = false;
  blockMenu.value.isOpen = false;
  blockMoveOpen.value.isOpen = false;
  pageMoveOpen.value = false;
  searchSheetOpen.value = false;
};

/** 当前光标 / 焦点所在块：工具条、+ 面板、长按块菜单共用同一套推导。 */
const resolveToolbarBlockId = (): string => {
  const sel = window.getSelection();
  const node = sel?.focusNode ?? sel?.anchorNode;
  const el = node ? (node.nodeType === 3 ? node.parentElement : node as HTMLElement) : null;
  const row = el?.closest('[data-block-id]') as HTMLElement | null;
  return row?.dataset.blockId || focusedTaskId.value || editingBlockId.value || lastEditedBlockId || '';
};

const openInsertSheet = () => {
  const id = resolveToolbarBlockId();
  if (!id) return;
  colorPanel.value = null;
  closeMobileSheets();
  actionMenuConfig.value.isOpen = false;
  insertSheet.value = { isOpen: true, blockId: id };
  markOverlayOpen();
};

/** 「+」面板的常用块类型：点击直接在当前块下方插入该类型并落光标。 */
const INSERT_SHEET_TYPES = [
  { type: 'text', label: '文本', icon: 'T' },
  { type: 'h1', label: '标题 1', icon: 'H1' },
  { type: 'h2', label: '标题 2', icon: 'H2' },
  { type: 'todo', label: '待办', icon: '☐' },
  { type: 'bullet', label: '无序列表', icon: '•' },
  { type: 'numbered', label: '编号列表', icon: '1.' },
  { type: 'quote', label: '引用', icon: '"' },
  { type: 'divider', label: '分割线', icon: '—' },
];

const insertBlockOfType = (type: string) => {
  const id = insertSheet.value.blockId || resolveToolbarBlockId();
  if (!id || !VALID_TYPES.includes(type)) return;
  const newId = insertTask(id, 'below');
  if (!newId) return;
  updateTask(newId, { type, payload: makePayload(type) });
  insertSheet.value.isOpen = false;
  // 分割线不可编辑，光标要送到下一块；其余块直接落在新块行首
  if (type === 'divider') focusAfterBlock(newId);
  else setFocusConfig(newId, 'start');
};

/**
 * 「@ / / / 收键盘」快捷命令。
 * 提及与斜杠命令刻意走 document.execCommand('insertText')：它会派发 input，
 * 由既有 handleInput 识别 [[ / 行首 /，复用同一套菜单与同步链路，不另建状态。
 * 面板按钮用 @pointerdown.prevent 保住 contenteditable 焦点，命令才能落到光标处。
 */
const runToolbarCommand = (kind: 'mention' | 'slash' | 'dismiss') => {
  const id = insertSheet.value.blockId || resolveToolbarBlockId();
  insertSheet.value.isOpen = false;
  if (kind === 'dismiss') {
    (document.activeElement as HTMLElement | null)?.blur?.();
    hideFormatToolbar();
    return;
  }
  if (!id) return;
  if (kind === 'slash') {
    const cur = activePage.value?.tasks.find((t: Task) => t.id === id);
    // slash 菜单只在行首触发：非空块先开一个空块，再把菜单挂到新块上
    if (cur && plainText(cur.content || '').trim() !== '') {
      const newId = insertTask(id, 'below');
      if (!newId) return;
      updateTask(newId, { content: '/' });
      activeSlashTaskId.value = newId;
      slashQuery.value = '';
      setFocusConfig(newId, 'end');
      return;
    }
  }
  const ae = document.activeElement as HTMLElement | null;
  if (!ae?.isContentEditable) inputRefs.value[id]?.focus();
  document.execCommand('insertText', false, kind === 'mention' ? '[[' : '/');
};

/** 面板里的格式命令：先收面板（链接弹窗 z-60 不能被 z-70 的面板盖住），再执行。
 *  按钮用 @pointerdown.prevent 保住 contenteditable 焦点与选区，execFormat 才能生效。 */
const runFormatFromSheet = (cmd: string) => {
  insertSheet.value.isOpen = false;
  colorPanel.value = null;
  execFormat(cmd);
};

const quickCommands = [
  { key: 'mention', icon: '@', label: '提及', run: () => runToolbarCommand('mention') },
  { key: 'slash', icon: '/', label: '命令', run: () => runToolbarCommand('slash') },
  { key: 'dismiss', icon: '⌨', label: '收键盘', run: () => runToolbarCommand('dismiss') },
  { key: 'convert', icon: 'T⇄', label: '转换', run: () => openActionMenuForBlock(insertSheet.value.blockId) },
];

const openActionMenuForBlock = (id: string) => {
  if (!id) return;
  // 同一块再点一次即关闭：T⇄ 既是入口也是开关，避免「只能开不能关」。
  // 但同一手势内的重复触发（部分输入法会补发一次 pointerdown）不算「再点一次」，
  // 否则刚开的面板会被自己的第二下关掉。
  if (actionMenuConfig.value.isOpen && actionMenuConfig.value.taskId === id) {
    // 手势令牌在部分输入法下会被额外 pointerdown 提前消费，补一条短时窗兜底
    if (overlayInOpeningGesture() || Date.now() - lastOverlayOpenAt < 300) return;
    actionMenuConfig.value.isOpen = false;
    return;
  }
  closeMobileSheets();
  menuQuery.value = '';
  menuActiveIndex.value = 0;
  colorPanel.value = null;
  // 不主动隐藏工具条：模板用 !actionMenuConfig.isOpen 让位，面板关闭后常驻工具条自动恢复
  actionMenuConfig.value = { isOpen: true, x: 0, y: 0, taskId: id };
  // 同步打手势时间戳，不依赖 watch 的刷新时序（讯飞下必须保证 Escape 守卫立即生效）
  markOverlayOpen();
};
// 工具条 T⇄：从当前选区 / 焦点块反推 blockId；触屏下菜单位置由底部面板 CSS 决定
const openActionMenuForCurrentBlock = () => { openActionMenuForBlock(resolveToolbarBlockId()); };

/** 长按块 / 工具条「⋯」：打开自有块菜单，收起格式工具条，避免两套菜单并存。 */
const openBlockMenu = (id: string) => {
  if (!id) return;
  cancelBlockLongPress();
  closeMobileSheets();
  colorPanel.value = null;
  blockMenu.value = { isOpen: true, blockId: id };
  markOverlayOpen();
};
const onEditorContextMenu = (e: MouseEvent) => {
  if (!isCoarsePointer.value) return;
  const row = (e.target as HTMLElement).closest('[data-block-id]') as HTMLElement | null;
  if (!row) return;
  const sel = window.getSelection();
  // 已有文字选区时保留系统 ActionMode 的复制 / 全选 / 分享，不抢用户刚选中的文字
  if (sel && !sel.isCollapsed) return;
  e.preventDefault();
  openBlockMenu(row.dataset.blockId || '');
};
const blockMenuTask = computed(() =>
  (activePage.value?.tasks ?? []).find((t: Task) => t.id === blockMenu.value.blockId) ?? null
);
const duplicateBlockFromMenu = () => {
  duplicateTask(blockMenu.value.blockId);
  blockMenu.value.isOpen = false;
};
const copyBlockText = () => {
  const t = blockMenuTask.value;
  if (t) {
    try { void navigator.clipboard?.writeText(plainText(t.content || '')).catch(() => { /* 忽略 */ }); }
    catch { /* WebView 无剪贴板权限时不影响其它操作 */ }
  }
  blockMenu.value.isOpen = false;
};
const deleteCurrentBlock = (id: string) => {
  const t = (activePage.value?.tasks ?? []).find((x: Task) => x.id === id);
  if (!t) return;
  closeMobileSheets();
  deleteBlockAndFocus(t);
};

/** 块 Move to：一次到位整理长文档，替代「一次一格」与手机上被移除的拖拽手柄。 */
const openBlockMove = (id: string) => {
  if (!id) return;
  closeMobileSheets();
  blockMoveOpen.value = { isOpen: true, blockId: id };
  markOverlayOpen();
};
const blockMoveTargets = computed(() => {
  const excluded = blockMoveOpen.value.blockId;
  return (activePage.value?.tasks ?? [])
    .filter((t: Task) => !t.deletedAt && t.id !== excluded)
    .map((t: Task) => ({ id: t.id, label: plainText(t.content || '').slice(0, 56) || `（${t.type}）` }));
});
const moveBlockTo = (target: 'start' | 'end' | string) => {
  const id = blockMoveOpen.value.blockId;
  const page = activePage.value;
  if (!id || !page) return;
  const list = page.tasks;
  const from = list.findIndex((t: Task) => t.id === id);
  if (from < 0) return;
  const [item] = list.splice(from, 1);
  let at: number;
  if (target === 'start') at = 0;
  else if (target === 'end') at = list.length;
  else {
    const ti = list.findIndex((t: Task) => t.id === target);
    at = ti < 0 ? list.length : ti + 1;
  }
  list.splice(at, 0, item);
  list.splice(0, list.length, ...writePrevIds(list));
  markStructureDirty(page.id);
  closeMobileSheets();
};

/** 页面 Move to：手机上改层级 / 换父页面，无需展开侧栏树拖拽。 */
const pageMoveTargets = computed(() => {
  const cur = activePage.value;
  if (!cur) return [];
  const excluded = new Set(collectSubtree(cur.id));   // 自身 + 所有子孙，防止成环
  return pages.value.filter((p) => !p.deletedAt && !p.isTemplate && !excluded.has(p.id));
});
const moveActivePageUnder = (targetId: string | null) => {
  const cur = activePage.value;
  if (!cur) return;
  if (targetId) movePageTo(cur.id, targetId, 'child');
  else {
    cur.parentId = null;
    pages.value.splice(0, pages.value.length, ...writePagePrevIds(pages.value));
    markDirty(cur.id);
  }
  pageMoveOpen.value = false;
  closePageMenu();
};

/** 移动端内容页全局搜索：复用侧栏的 searchQuery / searchResults / Recent / Favorites。 */
const openSearchSheet = () => {
  closeMobileSheets();
  actionMenuConfig.value.isOpen = false;
  searchQuery.value = '';
  searchSheetOpen.value = true;
  markOverlayOpen();
  nextTick(() => searchInputRef.value?.focus());
};
const pickSearchHit = (id: string) => {
  searchSheetOpen.value = false;
  searchQuery.value = '';
  selectPage(id);
};
const formatMenuConfig = ref({ isOpen: false, x: 0, y: 0, position: 'top', activeTaskId: '' });

// 拖拽排序状态
const draggableTaskId = ref<string | null>(null);
const draggedTaskId = ref<string | null>(null);
const dragOverTaskId = ref<string | null>(null);
const dropPosition = ref<'top' | 'bottom'>('bottom');

// 块拖拽到视口边缘时自动滚动文档（对齐 Notion）：HTML5 DnD 的 dragover 会持续派发，
// 但只有鼠标停在块上才触发，拖到空白处就不再滚动。这里用 rAF 循环按最后一次
// dragover 的 clientY 判断边缘距离，持续滚动 scrollEl（<main>），直到拖拽结束。
const DRAG_EDGE_PX = 96;        // 触发边缘滚动的热区高度
const DRAG_EDGE_MAX_SPEED = 18; // 每帧最大滚动像素（贴边越近越快）
let dragPointerY: number | null = null;
let dragAutoScrollRaf: number | null = null;
const stopDragAutoScroll = () => {
  if (dragAutoScrollRaf != null) cancelAnimationFrame(dragAutoScrollRaf);
  dragAutoScrollRaf = null;
  dragPointerY = null;
};
const stepDragAutoScroll = () => {
  dragAutoScrollRaf = null;
  const el = scrollEl.value;
  if (!draggedTaskId.value || !el || dragPointerY == null) return;
  const rect = el.getBoundingClientRect();
  const y = dragPointerY;
  let delta = 0;
  if (y < rect.top + DRAG_EDGE_PX) {
    const t = Math.max(0, Math.min(1, (rect.top + DRAG_EDGE_PX - y) / DRAG_EDGE_PX));
    delta = -Math.max(1, Math.round(t * DRAG_EDGE_MAX_SPEED));
  } else if (y > rect.bottom - DRAG_EDGE_PX) {
    const t = Math.max(0, Math.min(1, (y - (rect.bottom - DRAG_EDGE_PX)) / DRAG_EDGE_PX));
    delta = Math.max(1, Math.round(t * DRAG_EDGE_MAX_SPEED));
  }
  if (delta !== 0) {
    const before = el.scrollTop;
    el.scrollTop = Math.max(0, Math.min(el.scrollHeight - el.clientHeight, before + delta));
    if (el.scrollTop !== before) {
      scheduleRecompute();   // 虚拟滚动窗口跟随
      // 滚动后按指针位置重算落点：否则蓝线停在滚动前的块上，松手 drop 落到错位目标。
      updateDropTarget(dragPointerY, draggedTaskId.value);
    }
  }
  dragAutoScrollRaf = requestAnimationFrame(stepDragAutoScroll);
};
const startDragAutoScroll = () => {
  if (dragAutoScrollRaf == null) dragAutoScrollRaf = requestAnimationFrame(stepDragAutoScroll);
};
/** <main> 上的 dragover：块外空白区（边缘热区多在这里）也要更新指针并驱动滚动 */
const onMainDragOver = (e: DragEvent) => {
  if (!draggedTaskId.value) return;
  dragPointerY = e.clientY;
  startDragAutoScroll();
};

// Slash 菜单选项 (新增多媒体)
const activeSlashTaskId = ref<string | null>(null);
const slashIndex = ref(0);
const slashMenuPosition = ref('bottom');
const slashItemRefs = ref<HTMLElement[]>([]);
const setSlashItemRef = (el: any, index: number) => { if (el) slashItemRefs.value[index] = el; };
const slashOptions = [
  { id: 'text', label: '普通文本', icon: 'T', desc: '基础的文字段落', kw: 'text wenben duanluo 文本 段落' },
  { id: 'todo', label: '待办事项', icon: '[]', desc: '带有复选框的任务', kw: 'todo daiban 待办 任务 checkbox' },
  { id: 'h1', label: '一级标题', icon: 'H1', desc: '大尺寸科幻标题', kw: 'h1 heading biaoti 标题 一级' },
  { id: 'h2', label: '二级标题', icon: 'H2', desc: '中等尺寸副标题', kw: 'h2 heading biaoti 标题 二级' },
  { id: 'h3', label: '三级标题', icon: 'H3', desc: '小尺寸副标题', kw: 'h3 heading biaoti 标题 三级' },
  { id: 'bullet', label: '无序列表', icon: '•', desc: '基础的点状列表', kw: 'bullet list liebiao 列表 无序 项目符号' },
  { id: 'numbered', label: '编号列表', icon: '1.', desc: '自动编号的有序列表', kw: 'numbered num list liebiao 编号 有序 列表' },
  { id: 'toggle', label: '折叠列表', icon: '▸', desc: '可折叠展开的内容块', kw: 'toggle zhedie 折叠 展开' },
  { id: 'quote', label: '引用块', icon: '"', desc: '高亮引用的重要文字', kw: 'quote yinyong 引用' },
  { id: 'callout', label: '标注块', icon: '💡', desc: '带图标的高亮提示框', kw: 'callout biaozhu 标注 callout 提示' },
  { id: 'divider', label: '分割线', icon: '—', desc: '水平分割线', kw: 'divider hr fengexian 分割线' },
  { id: 'image', label: '图片媒体', icon: 'IMG', desc: '上传或拖拽图片解析', kw: 'image tupian 图片 媒体' },
  { id: 'codeblock', label: '代码片段', icon: '</>', desc: '多行语法高亮容器', kw: 'code daima 代码 片段' },
  { id: 'kanban', label: '看板数据库', icon: '|||', desc: '可视化状态追踪画板', kw: 'kanban kanban 看板 数据库' },
];
// 斜杠菜单支持关键字过滤（对齐 Notion：输入 /code 直接定位到代码片段）
const slashQuery = ref('');
const filteredSlashOptions = computed(() => {
  const q = slashQuery.value.trim().toLowerCase();
  if (!q) return slashOptions;
  return slashOptions.filter(o => o.label.toLowerCase().includes(q) || o.id.includes(q) || o.kw.includes(q));
});

// === 拖拽引擎实现 ===
const handleDragStart = (e: DragEvent, task: Task) => {
  // 只有从手柄按下才允许「块拖拽」。否则「拖动选中的文字」会冒泡触发 dragstart，
  // 被本处理器劫持成块拖拽并在 drop 时重排块（实测会打乱文档顺序）——这里直接取消。
  if (draggableTaskId.value !== task.id) { e.preventDefault(); return; }
  if (e.dataTransfer) { e.dataTransfer.effectAllowed = 'move'; e.dataTransfer.setData('text/plain', task.id); }
  draggedTaskId.value = task.id; formatMenuConfig.value.isOpen = false;
  startDragAutoScroll();
};
const handleDragOver = (e: DragEvent, task: Task) => {
  if (!draggedTaskId.value || draggedTaskId.value === task.id) return;
  dragPointerY = e.clientY;                 // 更新指针位置，rAF 会在拖到空白处时继续滚动
  startDragAutoScroll();
  dragOverTaskId.value = task.id;
  const rect = (e.currentTarget as HTMLElement).getBoundingClientRect();
  dropPosition.value = e.clientY < rect.top + rect.height / 2 ? 'top' : 'bottom';
};
const handleDragLeave = (_e: DragEvent, task: Task) => { if (dragOverTaskId.value === task.id) dragOverTaskId.value = null; };
const handleDrop = (e: DragEvent, task: Task) => {
  const draggedId = e.dataTransfer?.getData('text/plain');
  if (!draggedId || draggedId === task.id || !activePage.value) { resetDragState(); return; }
  const tasksList = activePage.value.tasks;
  const draggedIdx = tasksList.findIndex((t: Task) => t.id === draggedId);
  const targetIdx = tasksList.findIndex((t: Task) => t.id === task.id);
  if (draggedIdx > -1 && targetIdx > -1) {
    const [draggedItem] = tasksList.splice(draggedIdx, 1);
    const newTargetIdx = tasksList.findIndex((t: Task) => t.id === task.id);
    // 智能继承缩进等级
    draggedItem.indentLevel = task.indentLevel;
    tasksList.splice(dropPosition.value === 'top' ? newTargetIdx : newTargetIdx + 1, 0, draggedItem);
    // 就地写回 prevId，不整表替换对象引用（与 Enter / 粘贴路径一致）：
    // 避免 Android WebView 上正在编辑的块被 DOM 回写守卫跳过数据→DOM 同步而错乱。
    const rewritten = writePrevIds(tasksList);
    for (let i = 0; i < tasksList.length; i++) tasksList[i].prevId = rewritten[i].prevId;
    markStructureDirty(activePage.value.id);
  }
  resetDragState();
};
const handleDragEnd = () => resetDragState();
const resetDragState = () => {
  stopDragAutoScroll();
  draggedTaskId.value = null; dragOverTaskId.value = null; draggableTaskId.value = null;
};

// === 侧边栏页面拖拽（桌面 HTML5 DnD：重排 + 拖改层级，对齐 Notion） ===
const draggedPageId = ref<string | null>(null);
const dragOverPageId = ref<string | null>(null);
const pageDropPosition = ref<'top' | 'bottom' | 'child'>('bottom');

const onPageDragStart = (e: DragEvent, page: Page) => {
  if (e.dataTransfer) { e.dataTransfer.effectAllowed = 'move'; e.dataTransfer.setData('text/plain', page.id); }
  draggedPageId.value = page.id;
};
const onPageDragOver = (e: DragEvent, page: Page) => {
  if (!draggedPageId.value || draggedPageId.value === page.id) return;
  if (collectSubtree(draggedPageId.value).includes(page.id)) return;  // 不能拖进自己的子孙（成环）
  dragOverPageId.value = page.id;
  const rect = (e.currentTarget as HTMLElement).getBoundingClientRect();
  const ratio = (e.clientY - rect.top) / rect.height;
  // 上 30% → 插到目标前；下 30% → 插到目标后；中间 40% → 成为目标子页（缩进）
  pageDropPosition.value = ratio < 0.3 ? 'top' : ratio > 0.7 ? 'bottom' : 'child';
};
const onPageDragLeave = (page: Page) => { if (dragOverPageId.value === page.id) dragOverPageId.value = null; };
const onPageDrop = (e: DragEvent, page: Page) => {
  const draggedId = e.dataTransfer?.getData('text/plain') || draggedPageId.value;
  const pos = pageDropPosition.value;
  resetPageDrag();
  if (!draggedId || draggedId === page.id) return;
  movePageTo(draggedId, page.id, pos);
};
const resetPageDrag = () => { draggedPageId.value = null; dragOverPageId.value = null; };

// 触屏：按手指 Y 命中目标页面节点，更新蓝线/子级高亮（复用 top/bottom/child 判定）
const updatePageDropTarget = (clientY: number, dragId: string) => {
  const nodes = Array.from(document.querySelectorAll<HTMLElement>('[data-page-node]'));
  for (const el of nodes) {
    const r = el.getBoundingClientRect();
    if (clientY >= r.top && clientY <= r.bottom) {
      const id = el.dataset.pageNode!;
      if (id === dragId || collectSubtree(dragId).includes(id)) { dragOverPageId.value = null; return; }
      dragOverPageId.value = id;
      const ratio = (clientY - r.top) / r.height;
      pageDropPosition.value = ratio < 0.3 ? 'top' : ratio > 0.7 ? 'bottom' : 'child';
      return;
    }
  }
  dragOverPageId.value = null;
};

// 触屏长按拖拽页面（对齐 Notion 移动端）：长按 ~400ms 进入拖拽，轻点仍是选择
const onPageHandleTouchStart = (page: Page, e: TouchEvent) => {
  if (!isCoarsePointer.value) return;
  if ((e.target as HTMLElement).closest('button')) return;  // 行内按钮（收藏/新建/删除）不触发拖拽
  const t0 = e.touches[0];
  if (!t0) return;
  const startY = t0.clientY;
  let fired = false;
  const restore = () => { document.body.style.userSelect = ''; (document.body.style as any).webkitUserSelect = ''; };
  const cleanup = () => {
    window.clearTimeout(timer);
    window.removeEventListener('touchmove', onMove, TOUCH_MOVE_OPTS);
    window.removeEventListener('touchend', onEnd);
    window.removeEventListener('touchcancel', onCancel);
  };
  const timer = window.setTimeout(() => {
    if (fired) return;
    fired = true;
    draggedPageId.value = page.id;
    document.body.style.userSelect = 'none';
    (document.body.style as any).webkitUserSelect = 'none';
    (navigator as any).vibrate?.(15);
    updatePageDropTarget(startY, page.id);
  }, LONG_PRESS_MS);
  const onMove = (ev: TouchEvent) => {
    const ct = ev.touches[0];
    if (!ct) return;
    if (!fired) {
      if (Math.abs(ct.clientY - startY) > 10) cleanup();  // 滚动意图，取消长按（侧边栏本身可滚动）
      return;
    }
    if (ev.cancelable) ev.preventDefault();  // 拖拽中阻止侧边栏滚动
    updatePageDropTarget(ct.clientY, page.id);
  };
  const onEnd = () => {
    const wasFired = fired;
    cleanup();
    if (wasFired) {
      if (dragOverPageId.value && dragOverPageId.value !== page.id) {
        movePageTo(page.id, dragOverPageId.value, pageDropPosition.value);
      }
      resetPageDrag();
      restore();
    } else {
      selectPage(page.id);  // 轻点 → 选择
    }
  };
  const onCancel = () => { cleanup(); if (fired) { resetPageDrag(); restore(); } };
  window.addEventListener('touchmove', onMove, TOUCH_MOVE_OPTS);
  window.addEventListener('touchend', onEnd);
  window.addEventListener('touchcancel', onCancel);
};

// 把 draggedId 移到 targetId 的前/后（同级重排）或其下（改 parentId 成为子页）
const movePageTo = (draggedId: string, targetId: string, pos: 'top' | 'bottom' | 'child') => {
  const list = pages.value;
  const dragged = list.find((p) => p.id === draggedId);
  const target = list.find((p) => p.id === targetId);
  if (!dragged || !target) return;
  if (collectSubtree(draggedId).includes(targetId)) return;  // 成环保护
  const from = list.findIndex((p) => p.id === draggedId);
  if (from < 0) return;
  list.splice(from, 1);
  if (pos === 'child') {
    dragged.parentId = targetId;                 // 成为目标的子页
    const ti = list.findIndex((p) => p.id === targetId);
    list.splice(ti + 1, 0, dragged);             // 紧跟目标 → 其第一个子页
  } else {
    dragged.parentId = target.parentId ?? null;  // 与目标同级（重排）
    const ti = list.findIndex((p) => p.id === targetId);
    list.splice(pos === 'top' ? ti : ti + 1, 0, dragged);
  }
  // 顺序已变：重写整条页面 prevId 链，保证跨端合并时顺序可确定性还原（与块级一致）
  const prevBefore = new Map(list.map((p) => [p.id, p.prevId ?? null]));
  list.splice(0, list.length, ...writePagePrevIds(list));
  // 只改数组元素、引用与 length 都不变 → 结构 watch 不会触发，排序会永远停在本端。
  // prevId / parentId 都是同步字段，显式标脏，让统一上推口把顺序带到其它设备。
  for (const p of list) {
    if (prevBefore.get(p.id) !== (p.prevId ?? null)) markDirty(p.id);
  }
  markDirty(draggedId);
};

// === 触屏长按拖拽引擎（移动端块排序，对齐 Notion 移动端） ===
// 桌面用原生 HTML5 DnD（见 handleDragStart 等）；触屏无 DnD，改为：
// 手柄长按 ~400ms 进入拖拽 → 手指移动实时高亮目标块（复用桌面蓝线视觉）
// → 松手落位（继承目标缩进 + 重写 prevId 链）。轻点（未长按）仍打开操作菜单。
const TOUCH_MOVE_OPTS: AddEventListenerOptions = { passive: false };
const restoreUserSelect = () => { document.body.style.userSelect = ''; (document.body.style as any).webkitUserSelect = ''; };

// 按手指 Y 命中目标块，更新蓝线指示（复用桌面 dragOverTaskId / dropPosition 视觉）
const updateDropTarget = (clientY: number, dragId: string) => {
  const blocks = Array.from(document.querySelectorAll<HTMLElement>('[data-block-id]'));
  for (const el of blocks) {
    const r = el.getBoundingClientRect();
    if (clientY >= r.top && clientY <= r.bottom) {
      const id = el.dataset.blockId!;
      if (id === dragId) { dragOverTaskId.value = null; return; }
      dragOverTaskId.value = id;
      dropPosition.value = clientY < r.top + r.height / 2 ? 'top' : 'bottom';
      return;
    }
  }
  // 手指超出所有块范围：吸附到首 / 尾
  if (blocks.length) {
    const first = blocks[0], last = blocks[blocks.length - 1];
    if (clientY < first.getBoundingClientRect().top) { dragOverTaskId.value = first.dataset.blockId!; dropPosition.value = 'top'; }
    else if (clientY > last.getBoundingClientRect().bottom) { dragOverTaskId.value = last.dataset.blockId!; dropPosition.value = 'bottom'; }
    else dragOverTaskId.value = null;
  }
};

// 松手落位：把拖动块移到目标前 / 后，继承缩进并重写 prevId 链（与桌面 handleDrop 一致）
const finishTouchDrag = () => {
  const dragId = draggedTaskId.value;
  const overId = dragOverTaskId.value;
  if (dragId && overId && overId !== dragId && activePage.value) {
    const list = activePage.value.tasks;
    const from = list.findIndex((t: Task) => t.id === dragId);
    const target = list.find((t: Task) => t.id === overId);
    if (from > -1 && target) {
      const [item] = list.splice(from, 1);
      const newTo = list.findIndex((t: Task) => t.id === overId);
      item.indentLevel = target.indentLevel;
      list.splice(dropPosition.value === 'top' ? newTo : newTo + 1, 0, item);
      list.splice(0, list.length, ...writePrevIds(list));
      markStructureDirty(activePage.value.id);
    }
  }
  resetDragState();
  restoreUserSelect();
};

// 触屏长按拖拽阈值（可配置）：移动超过 LONG_PRESS_MOVE_CANCEL_PX 视为滚动意图、长按超过 LONG_PRESS_MS 进入拖拽
const LONG_PRESS_MS = 400;
const LONG_PRESS_MOVE_CANCEL_PX = 10;
const onHandleTouchStart = (task: Task, e: TouchEvent) => {
  if (!isCoarsePointer.value || !activePage.value) return;
  const t0 = e.touches[0];
  if (!t0) return;
  const startX = t0.clientX, startY = t0.clientY;
  let fired = false;
  const cleanup = () => {
    window.clearTimeout(timer);
    window.removeEventListener('touchmove', onMove, TOUCH_MOVE_OPTS);
    window.removeEventListener('touchend', onEnd);
    window.removeEventListener('touchcancel', onCancel);
  };
  const timer = window.setTimeout(() => {
    if (fired) return;
    fired = true;
    draggedTaskId.value = task.id;
    document.body.style.userSelect = 'none';
    (document.body.style as any).webkitUserSelect = 'none';
    (navigator as any).vibrate?.(15);
    updateDropTarget(startY, task.id);
  }, LONG_PRESS_MS);
  const onMove = (ev: TouchEvent) => {
    const ct = ev.touches[0];
    if (!ct) return;
    // 未进入拖拽：移动超过阈值即视为滚动意图，取消长按（不拦截页面滚动）
    if (!fired) {
      if (Math.abs(ct.clientX - startX) > LONG_PRESS_MOVE_CANCEL_PX || Math.abs(ct.clientY - startY) > LONG_PRESS_MOVE_CANCEL_PX) cleanup();
      return;
    }
    // 已进入拖拽：阻止页面滚动、实时更新落点，并驱动边缘自动滚动
    if (ev.cancelable) ev.preventDefault();
    dragPointerY = ct.clientY;
    startDragAutoScroll();
    updateDropTarget(ct.clientY, task.id);
  };
  const onEnd = (ev: TouchEvent) => {
    const wasFired = fired;
    cleanup();
    stopDragAutoScroll();
    if (wasFired) {
      finishTouchDrag();
    } else {
      // 轻点 → 打开操作菜单。关键：阻止浏览器在 touchend 之后派发的「兼容鼠标事件」
      // （合成 mousedown 会立刻命中全局 mousedown 监听，而此刻菜单 DOM 尚未挂载，
      // 被判定为「菜单外点击」→ isOpen 被置回 false，表现为「点了没反应」）。
      // preventDefault 可抑制这一合成事件序列。
      if (ev.cancelable) ev.preventDefault();
      openActionMenuAtTouch(task.id, ev);
    }
  };
  const onCancel = () => { cleanup(); if (fired) { resetDragState(); restoreUserSelect(); } };
  window.addEventListener('touchmove', onMove, TOUCH_MOVE_OPTS);
  window.addEventListener('touchend', onEnd);
  window.addEventListener('touchcancel', onCancel);
};

// === 撤销 / 重做（快照式历史栈） ===
// 关键：必须自己接管 Cmd/Ctrl+Z。否则浏览器原生 undo 会直接回滚 contenteditable 的 DOM，
// 与 Vue 的响应式数据分叉，随后任何一次输入都会把错乱的 DOM 写回数据。
const undoStack = ref<string[]>([]);
const redoStack = ref<string[]>([]);
let isRestoring = false;
const MAX_HISTORY = 100;

function makeDebounce<T extends (...args: any[]) => void>(fn: T, wait: number) {
  let timer: ReturnType<typeof setTimeout> | null = null;
  const wrapped = (...args: Parameters<T>) => {
    if (timer) clearTimeout(timer);
    timer = setTimeout(() => { timer = null; fn(...args); }, wait);
  };
  return Object.assign(wrapped, { cancel: () => { if (timer) { clearTimeout(timer); timer = null; } } });
}
const snapshot = () => JSON.stringify({ pages: pages.value, activePageId: activePageId.value });

const commitHistory = () => {
  if (isRestoring) return;
  const snap = snapshot();
  if (undoStack.value[undoStack.value.length - 1] === snap) return;
  undoStack.value.push(snap);
  if (undoStack.value.length > MAX_HISTORY) undoStack.value.shift();
  redoStack.value = [];
};
// 连续打字合并为一条历史记录，避免每个字符一步
const debouncedCommit = makeDebounce(commitHistory, 800);

const restore = (snap: string) => {
  isRestoring = true;
  debouncedCommit.cancel(); // 撤销/重做本身绝不能产生新的历史记录
  try {
    const parsed = JSON.parse(snap);
    pages.value = parsed.pages;
    if (parsed.activePageId && pages.value.some((p: Page) => p.id === parsed.activePageId)) activePageId.value = parsed.activePageId;
  } catch { /* 快照损坏则放弃本次回退 */ }
  nextTick(() => { isRestoring = false; });
};
const undo = () => {
  if (undoStack.value.length === 0) return;
  const current = snapshot();
  redoStack.value.push(current);
  let target = undoStack.value.pop() as string;
  if (target === current && undoStack.value.length > 0) target = undoStack.value.pop() as string;
  restore(target);
};
const redo = () => {
  if (redoStack.value.length === 0) return;
  undoStack.value.push(snapshot());
  restore(redoStack.value.pop() as string);
};

// === 标题区 ⇄ 正文区 的光标流转（对齐 Notion） ===
const titleInputRef = ref<HTMLTextAreaElement | null>(null);

// 标题随内容自动增高（Notion 标题多行时整块撑高，不出现横向滚动/溢出）
const autoGrowTitle = (el: HTMLTextAreaElement | null) => {
  if (!el) return;
  el.style.height = 'auto';
  el.style.height = el.scrollHeight + 'px';
};

// 标题采用「非受控 DOM + 手动同步」而非 v-model。
// Android WebView 的 IME 在组词（composition）期间会维护自己的 composing span；
// 此时任何一次响应式 value patch（本地 markDirty / 同步回包 / dataVersion 引发的重渲染）
// 都可能重写 input.value、打断组词，表现为「在光标处输入的字被追加到最末尾」。
// 因此：编辑期间 DOM 即真相，绝不反向回写；只在未聚焦且数据确实变化时把值同步进 DOM。
const titleComposing = ref(false);
let titleComposingAt = 0;
// WebView / 系统输入法偶尔不派发 compositionend（切页、输入控件被卸载、IME 被强杀）。
// 组词标志若永久留在 true，标题回填会被一直挡住，表现为空白「无标题」直到点一下别处。
const TITLE_COMPOSING_TIMEOUT = 2500;
const composingActive = (): boolean => {
  if (!titleComposing.value) return false;
  if (Date.now() - titleComposingAt > TITLE_COMPOSING_TIMEOUT) {
    titleComposing.value = false;
    return false;
  }
  return true;
};

const onTitleInput = (e: Event) => {
  const v = (e.currentTarget as HTMLInputElement).value;
  const p = activePage.value;
  if (!p || p.title === v) return;
  // 部分 IME 在组词开始时会先派发一个 value='' 的 input：直接写模型会把标题清空，
  // 还会经 markDirty 把空标题同步到其它设备，变成「标题偶尔自己变空」。
  if (composingActive() && v === '' && p.title) return;
  p.title = v;
  markDirty(p.id);
  autoGrowTitle(e.currentTarget as HTMLTextAreaElement);
};
const onTitleCompositionStart = () => {
  titleComposing.value = true;
  titleComposingAt = Date.now();
};
const onTitleCompositionEnd = (e: CompositionEvent) => {
  titleComposing.value = false;
  // 部分输入法 compositionend 后不再派发 input，这里补一次，确保模型拿到最终值
  onTitleInput(e);
};
const onTitleBlur = () => { titleComposing.value = false; nextTick(syncTitleDom); };

const syncTitleDom = () => {
  const el = titleInputRef.value;
  const p = activePage.value;
  if (!el || !p) return;
  const v = p.title ?? '';
  if (el.value === v) { autoGrowTitle(el); return; }
  // 组词中绝不回写：重写 input.value 会打断 composing span（Android IME）。
  if (composingActive()) return;
  const focused = document.activeElement === el;
  // DOM 被清空但模型仍有值 = 非用户操作（input 重挂载 / 同步整表替换），必须自愈；
  // 其余聚焦态的普通打字仍不回写，保护光标位置和未提交的输入。
  if (focused && !(el.value === '' && v !== '')) return;
  const caret = el.selectionStart ?? v.length;
  el.value = v;
  if (focused) {
    const pos = Math.min(caret, v.length);
    try { el.setSelectionRange(pos, pos); } catch { /* 不支持选区时忽略 */ }
  }
  autoGrowTitle(el);
};

// 触发源必须包含「页面对象引用」和「input DOM 引用」：
//   - 远端同步每次都会整表替换 pages，activePage 是新对象但 title 字符串相同，
//     只监听 title 的 watch 不会触发；
//   - <main :key="activePage.id"> 切页时整个重挂载，新 input 的 value 天然是空。
// 这两种情况都必须重新回填，否则标题栏就停在 placeholder「无标题」。
watch(
  [() => activePage.value, () => activePage.value?.title, activePageId, titleInputRef],
  (cur, prev) => {
    // 切页时解除上一页遗留的组词保护（正文块早有同一处理，标题此前漏了）。
    if (prev && cur[2] !== prev[2]) {
      titleComposing.value = false;
      titleComposingAt = 0;
    }
    nextTick(syncTitleDom);
  },
  { immediate: true },
);
// immediate 那次 DOM 尚未挂载，补一次首屏同步
onMounted(() => { nextTick(syncTitleDom); });

// 图片资产解析：payload.url 可能是 asset:<id>（新数据）或 data:...（旧数据）或外链。
// 同步命中缓存立即返回；未命中时异步解析并写入缓存，触发模板重渲染。
const assetUrlCache = reactive<Record<string, string>>({});
// P2：另一台设备补传图片成功后服务端广播 ASSET_READY，assets.ts 拉回 blob 并派发此事件。
// 让旧的空 src 与缓存尺寸失效，computed 会重新走 resolveAssetUrl 命中新的 blob URL。
const onAssetReadyEvent = (e: Event) => {
  const ref = (e as CustomEvent<{ ref?: string }>).detail?.ref;
  if (!ref || !isAssetRef(ref)) return;
  delete assetUrlCache[ref];
  delete imageDims[ref];
};
window.addEventListener('nexus-asset-ready', onAssetReadyEvent);
onUnmounted(() => window.removeEventListener('nexus-asset-ready', onAssetReadyEvent));
const resolveAssetUrl = (url: string | undefined): string => {
  if (!url) return '';
  if (!isAssetRef(url)) return url; // 旧 data: 或外链，直接用
  const hit = assetUrlCache[url];
  if (hit) return hit;
  void resolveAsset(url).then((resolved) => {
    if (resolved) assetUrlCache[url] = resolved;
  });
  return '';
};

// 记录图片自然尺寸：写入 imageDims（按 asset 引用聚合），并让 offsets 用新尺寸重算，
// 使虚拟滚动的估算高度更准、滚动条行程稳定（修「拖不到底」）。
const recordImageDims = (ref: string | undefined, w: number, h: number) => {
  if (!ref || w <= 0 || h <= 0) return;
  const cur = imageDims[ref];
  if (cur && cur.w === w && cur.h === h) return;
  imageDims[ref] = { w, h };
  heightsVersion++;
  nextTick(() => recomputeRange());
};
// 图片加载完成：取真实尺寸回填（覆盖导入/未存尺寸的旧图）
const onImgLoad = (ref: string | undefined, e: Event) => {
  const im = e.target as HTMLImageElement;
  if (im && im.naturalWidth > 0) recordImageDims(ref, im.naturalWidth, im.naturalHeight);
};
// 给 <img> 预留「宽高比占位」：尺寸已知时高度在加载前就正确，异步加载不再撑高重排（修行抖动）。
const imageStyle = (ref: string | undefined): Record<string, string> => {
  if (!ref) return {};
  const d = imageDims[ref];
  if (!d || d.w <= 0) return {};
  return { aspectRatio: `${d.w} / ${d.h}`, width: `${d.w}px` };
};

// 当前页所有图片引用预热，确保首屏就有 src；同时预读自然尺寸，让虚拟滚动的估算高度接近真实值
watch(
  // 封面单独变化（tasks 不变）时也要预热，否则新加的封面读不到自然尺寸
  () => [activePage.value?.tasks, activePage.value?.cover] as const,
  () => {
    const tasks = activePage.value?.tasks;
    if (!tasks) return;
    const refs = tasks
      .filter((t: Task) => t.type === 'image' && isAssetRef(t.payload?.url))
      .map((t: Task) => t.payload!.url as string);
    const cover = activePage.value?.cover;
    if (cover && isAssetRef(cover)) refs.push(cover);
    if (refs.length > 0) {
      void warmAssets(refs);
      // 预读尺寸：每张图解析出 blob URL 后用一次 Image 取 naturalWidth/Height，回填 imageDims。
      // 这样打开长文档时，视口下方未挂载的图片也能拿到真实宽高比 → 估算高度准确 → 滚动条行程稳定（修拖不到底）。
      for (const ref of refs) {
        if (imageDims[ref]) continue;
        void resolveAsset(ref).then((u) => {
          if (!u) return;
          const im = new Image();
          im.onload = () => recordImageDims(ref, im.naturalWidth, im.naturalHeight);
          im.src = u;
        });
      }
    }
  },
  { immediate: true, deep: false },
);

// === 文档图标（Page Icon，对齐 Notion）===
// 一套状态同时服务侧边栏与标题区两个入口；icon 存在 Page 上，三端同步自动继承
const iconPicker = ref<{ pageId: string; anchorEl: HTMLElement | null } | null>(null);

// 设置面板（原生底部 Tab 已移除，设置入口在侧边栏右上角齿轮）
const settingsOpen = ref(false);
const openSettings = (_e?: MouseEvent) => { settingsOpen.value = true; };

// === 历史脏标题清理 ===
// 早先版本导入 Notion ZIP 时把文件名尾部的 32 位 id 一起当成了标题，
// 已导入的页面不会自动受益于新的导入逻辑，这里提供一次性体检 + 清理。
const notionIdTitleCount = computed(
  () => pages.value.filter((p) => !p.deletedAt && hasNotionIdSuffix(p.title ?? '')).length,
);
const cleanNotionIdTitles = () => {
  let n = 0;
  for (const p of pages.value) {
    if (p.deletedAt || !hasNotionIdSuffix(p.title ?? '')) continue;
    p.title = stripNotionId(p.title);
    n++;
  }
  return n;   // 就地改 title，经 pages 的 deep watch -> stampUpdated + 上推同步
};

// === 历史「标题回显块」清理 ===
// Notion 导出的 .md 首行 `# 标题` 被早期导入器连同文件名（已作为 page.title）一起写进正文，
// 于是标题栏与正文首块重复显示同一串字。导入逻辑已改为导入时剔除，但已导入的页面
// 不会自动受益，这里提供一次性体检 + 清理：打墓碑（不物理删除），随同步删除且可恢复。
const titleEchoBlockCount = computed(() => {
  let n = 0;
  for (const p of pages.value) {
    if (p.deletedAt) continue;
    if (findLeadingTitleEcho(p.tasks ?? [], p.title ?? '')) n++;
  }
  return n;
});
const cleanTitleEchoBlocks = () => {
  const now = Date.now();
  let n = 0;
  const touched = new Set<string>();
  for (const p of pages.value) {
    if (p.deletedAt) continue;
    const echo = findLeadingTitleEcho(p.tasks ?? [], p.title ?? '');
    if (!echo) continue;
    echo.deletedAt = now;
    echo.updatedAt = now;
    n++;
    touched.add(p.id);
  }
  // 就地改 deletedAt 不改 id 序列，pages 的 id 签名 watch 不触发，需显式标脏并上推
  if (touched.size > 0) {
    for (const id of touched) markDirty(id);
    flushPendingSave();
  }
  return n;
};

// === 历史死链修复 ===
// 早期 Notion 导入把页内链接压成了 href="#" 死链（点开是空白页）。
// 这里按「链接文字 → 页面标题」做模糊匹配，把能认出来的还原成真正的页内链接
// （data-page-id），还原的点进来即可在应用内跳转；认不出 / 指向自己的保持原样。
const DEAD_LINK_RE = /<a\b([^>]*?)\bhref\s*=\s*["']#?["']([^>]*?)>([\s\S]*?)<\/a>/gi;
const normalizeTitle = (s: string): string => stripNotionId((s ?? '').trim().toLowerCase());

const deadLinkCount = computed(() => {
  let n = 0;
  for (const p of pages.value) {
    if (p.deletedAt) continue;
    for (const t of p.tasks ?? []) {
      if (!t.content) continue;
      DEAD_LINK_RE.lastIndex = 0;
      while (DEAD_LINK_RE.exec(t.content)) n++;
    }
  }
  return n;
});

const cleanDeadLinks = () => {
  // 标题（已去除 Notion id、转小写）-> 页面 id（同标题取第一个）
  const byTitle = new Map<string, string>();
  for (const p of pages.value) {
    if (p.deletedAt) continue;
    const key = normalizeTitle(p.title ?? '');
    if (key && !byTitle.has(key)) byTitle.set(key, p.id);
  }
  let fixed = 0;
  for (const p of pages.value) {
    if (p.deletedAt) continue;
    for (const t of p.tasks ?? []) {
      if (t.deletedAt || !t.content) continue;
      DEAD_LINK_RE.lastIndex = 0;
      const next = t.content.replace(DEAD_LINK_RE, (_tag, _pre, _post, inner) => {
        const text = inner.replace(/<[^>]+>/g, '').trim();
        const target = byTitle.get(normalizeTitle(text));
        if (!target || target === p.id) return _tag; // 认不出或指向自己则不动
        fixed++;
        return `<a data-page-id="${target}" href="#${target}">${inner}</a>`;
      });
      if (next !== t.content) t.content = next;
    }
  }
  return fixed;   // 就地改 content，经 pages 的 deep watch -> stampUpdated + 上推同步
};

// === 历史重复块清理（导入翻倍导致） ===
// 反复覆盖导入会让同一份内容在服务端并集出多份：块级合并只增不减（见 useSync.mergePages /
// 后端 _tasks_lww 注释），旧块没墓碑就永久残留。这里按「类型 + 纯文本 + 图片 URL」指纹，
// 把每页里重复出现的块标成墓碑（保留首份），随同步上推，服务端据此删除，不再并集成双份。
const duplicateBlockCount = computed(() => {
  let n = 0;
  for (const p of pages.value) {
    if (p.deletedAt) continue;
    const seen = new Set<string>();
    for (const t of p.tasks ?? []) {
      if (t.deletedAt) continue;
      const k = blockContentKey(t);
      if (seen.has(k)) n++;
      else seen.add(k);
    }
  }
  return n;
});

const dedupBlocks = () => {
  let n = 0;
  const now = Date.now();
  const touched = new Set<string>();
  for (const p of pages.value) {
    if (p.deletedAt) continue;
    const seen = new Set<string>();
    let changed = false;
    for (const t of p.tasks ?? []) {
      if (t.deletedAt) continue;
      const k = blockContentKey(t);
      if (seen.has(k)) { t.deletedAt = now; t.updatedAt = now; n++; changed = true; }
      else seen.add(k);
    }
    if (changed) touched.add(p.id);
  }
  // 就地改 deletedAt 不改 id 序列，pages 的 id 签名 watch 不触发，需显式标脏并上推
  if (touched.size > 0) {
    for (const id of touched) markDirty(id);
    flushPendingSave();
  }
  return n;
};

// === 历史重复文档清理（反复导入同一批 ZIP 导致） ===
// 按「标题」分组；组内再按「去重后的唯一块集合」指纹细分：同一份文档被多次导入只会多出
// 内容一致的副本（或仅重复块数量不同），这些"基本相同"的副本自动合并——按封面+图标优先、
// 其次块更多、再其次更新更晚，保留最优一份，其余整页打墓碑随同步删除。
// 标题相同但唯一块集合不同（真·内容不同）的，只各留一份、绝不误删，留给用户人工核对/改名。
// 核心分组/挑选逻辑抽到 importMerge.planDuplicatePages（纯函数，已单测覆盖）。
const duplicateDocPreview = computed(() => {
  const plan = planDuplicatePages(pages.value);
  return { toDelete: plan.toDelete.length, divergentGroups: plan.divergentGroups.length };
});

const duplicateDocCount = computed(() => duplicateDocPreview.value.toDelete);
const divergentDocCount = computed(() => duplicateDocPreview.value.divergentGroups);

const dedupPages = () => {
  const plan = planDuplicatePages(pages.value);
  const now = Date.now();
  let deleted = 0;
  const touched = new Set<string>();
  const byId = new Map(pages.value.map((p) => [p.id, p]));
  for (const id of plan.toDelete) {
    const p = byId.get(id);
    if (!p || p.deletedAt) continue;
    p.deletedAt = now; p.updatedAt = now; deleted++; touched.add(id);
  }
  if (touched.size > 0) {
    for (const id of touched) markDirty(id);
    flushPendingSave();
  }
  return { deleted, divergentGroups: plan.divergentGroups.length };
};

// === 误杀块恢复（清理重复块旧指纹把不同代码块当重复误杀的事故修复） ===
const wronglyKilledCount = computed(() => planWronglyKilledBlocks(pages.value).total);

const restoreWronglyKilledBlocks = () => {
  const { byPage, total } = planWronglyKilledBlocks(pages.value);
  if (total === 0) return 0;
  const now = Date.now();
  const byId = new Map(pages.value.map((p) => [p.id, p]));
  for (const [pid, ids] of byPage) {
    const p = byId.get(pid);
    if (!p) continue;
    const want = new Set(ids);
    let changed = false;
    for (const t of p.tasks ?? []) {
      if (!t.deletedAt || !want.has(t.id)) continue;
      t.deletedAt = undefined; t.updatedAt = now; // 清墓碑并抬高 updatedAt，LWW 下复活覆盖服务端墓碑
      changed = true;
    }
    if (changed) markDirty(p.id);
  }
  flushPendingSave();
  return total;
};

// === 页面级「···」菜单（对齐 Notion：页面操作收敛到内容页右上角） ===
const pageMenuConfig = ref<{ isOpen: boolean; x: number; y: number }>({ isOpen: false, x: 0, y: 0 });
const openPageMenu = (e: MouseEvent) => {
  e.stopPropagation();
  const rect = (e.currentTarget as HTMLElement).getBoundingClientRect();
  pageMenuConfig.value = { isOpen: true, x: rect.left, y: rect.bottom + 4 };
};
const closePageMenu = () => { pageMenuConfig.value.isOpen = false; };

/**
 * 任何浮层打开、或从一个浮层直接切到另一个，都刷新抑制窗口时间戳。
 * 用「当前是哪个浮层」的签名而不是布尔：从 + 面板直接切到转换面板时
 * 「是否有浮层」始终为 true，布尔监听会漏掉这次切换，合成 click 仍会误关。
 */
watch(
  () => [
    actionMenuConfig.value.isOpen ? 'action' : '',
    pageMenuConfig.value.isOpen ? 'pageMenu' : '',
    linkDialog.value.visible ? 'link' : '',
    insertSheet.value.isOpen ? 'insert' : '',
    blockMenu.value.isOpen ? 'blockMenu' : '',
    blockMoveOpen.value.isOpen ? 'blockMove' : '',
    pageMoveOpen.value ? 'pageMove' : '',
    searchSheetOpen.value ? 'search' : '',
  ].filter(Boolean).join('|'),
  (sig, prev) => { if (sig && sig !== prev) markOverlayOpen(); }
);

// 反向链接面板（复用已有 backlinks computed：引用了当前页的其它页面）
const backlinksOpen = ref(false);
const openBacklinks = () => { backlinksOpen.value = true; };
const closeBacklinks = () => { backlinksOpen.value = false; };

// === 页面历史版本面板（本地快照，可恢复 / 删除） ===
const historyOpen = ref(false);
const historyPageId = ref<string | null>(null);
const pageVersions = ref<PageVersion[]>([]);
const openPageHistory = async () => {
  if (!activePage.value) return;
  historyPageId.value = activePage.value.id;
  // getPageHistory 在线时以服务端快照为准（跨设备一致），离线时回退本地缓存
  pageVersions.value = await getPageHistory(activePage.value.id);
  historyOpen.value = true;
};
const closePageHistory = () => { historyOpen.value = false; };
// 任一「菜单 / 模态」浮层打开时，锁定背景（主编辑区 + 侧边栏）滚动，
// 避免鼠标在浮层外滚轮时背景跟着滑（对齐 Notion：弹出菜单后背景不滚动）。
// 浮层自身是 fixed 独立容器、自带滚动，不受影响；小下拉（slash/mention/格式栏）不纳入，避免影响编辑滚动。
// 提前声明：overlayOpen（下方 computed）会在 setup 期被 immediate watch 读取，
// 其 getter 引用了 importWizardOpen，故须在 overlayOpen 之前初始化，否则暂时性死区 → 白屏。
const importWizardOpen = ref(false);
const overlayOpen = computed(() =>
  anyMobileSheetOpen.value ||
  actionMenuConfig.value.isOpen ||
  pageMenuConfig.value.isOpen ||
  settingsOpen.value ||
  importWizardOpen.value ||
  trashOpen.value ||
  historyOpen.value ||
  backlinksOpen.value
);
// 浮层开关也需即时刷新下拉刷新状态：浮层打开（如设置界面）时禁用原生下拉刷新，
// 否则下滑是在滚浮层内容却触发全局刷新。
watch(overlayOpen, syncPullRefresh);
// 恢复历史版本：优先走服务端原子覆盖（bump revision + barrier 广播），
// 让所有端都收敛到同一版本；离线时才退回本地改写（下次联网走普通 LWW）。
const restoreVersion = async (v: PageVersion) => {
  if (!activePage.value) return;
  const pid = activePage.value.id;
  historyOpen.value = false;
  // 带 snapshotId 走服务端权威恢复：后端会把「恢复前」状态也存成快照并广播 barrier，
  // 所有设备内容收敛；历史列表本身由各端打开面板时从服务端快照表拉取。
  const authoritative = await restorePageVersion(pid, { title: v.title, tasks: v.tasks }, v.id);
  if (authoritative) {
    applyAuthoritativeRestore(authoritative);
    flashDataMsg('已恢复该版本并同步到所有设备');
    return;
  }
  activePage.value.title = v.title;
  activePage.value.tasks = JSON.parse(JSON.stringify(v.tasks));
  markDirty(pid);
  flashDataMsg('已本地恢复该版本（联网后将尝试同步）');
};
const deleteVersion = async (ts: number, id?: string) => {
  if (!historyPageId.value) return;
  pageVersions.value = await deletePageVersion(historyPageId.value, ts, id);
};
const clearHistory = async () => {
  if (!historyPageId.value) return;
  await clearPageHistory(historyPageId.value);
  pageVersions.value = [];
};
// 老版本历史只存本机 IndexedDB；一键把无服务端 id 的遗留版本上推，让其它设备也能看到。
const historyMigrating = ref(false);
const hasLegacyVersions = computed(() => pageVersions.value.some((v) => !v.id));
const migrateHistory = async () => {
  if (!historyPageId.value || historyMigrating.value) return;
  historyMigrating.value = true;
  try {
    const r = await migrateLocalHistory(historyPageId.value);
    if (r.total === 0) flashDataMsg('没有需要上传的本地历史版本');
    else if (r.failed === 0) flashDataMsg(`已上传 ${r.uploaded} 个历史版本到云端，其它设备打开即可看到`);
    else flashDataMsg(`上传完成：成功 ${r.uploaded} 个，失败 ${r.failed} 个（可重试）`);
    // 重新拉取：服务端为准 + 合并，刷新面板里的 id
    pageVersions.value = await getPageHistory(historyPageId.value);
  } finally {
    historyMigrating.value = false;
  }
};
const formatVersionTime = (ts: number): string => {
  const d = new Date(ts);
  const pad = (n: number) => String(n).padStart(2, '0');
  return `${d.getFullYear()}-${pad(d.getMonth() + 1)}-${pad(d.getDate())} ${pad(d.getHours())}:${pad(d.getMinutes())}`;
};

// === Notion 导入向导（预览式：先解析展示页面树，勾选确认后再导入） ===
const importFileInput = ref<HTMLInputElement | null>(null);
const importPreview = ref<{ pages: Page[]; report: Array<{ title: string; blocks: number; images: number; downgraded: number }>; imageFailures: number; imageVerifyFailures: number; verifyFailures: Array<{ title: string; block: number }>; sources: Array<{ file: string; count: number; error?: string }> } | null>(null);
const importGroups = ref<Array<{ file: string; pages: Page[]; error?: string }>>([]);  // 多文件按来源分组预览
const importLoading = ref(false);
const importWizardMsg = ref('');
const importSelected = ref<Set<string>>(new Set());
const importConflictIds = ref<Set<string>>(new Set());  // 与现有存活页同名的待导入页（默认不勾选，避免盲目创建重复）
// 重新导入时的「重复文档」处理：开启则自动覆盖已存在的同名页（连同子树），跳过逐页选择。
// 持久化，免得每次导入都要重新勾——这是为「导出 ZIP → 再导入还原」的无损往返准备的常驻开关。
const IMPORT_OVERWRITE_KEY = 'nexus_import_overwrite';
const importOverwrite = ref<boolean>(
  (() => { try { return localStorage.getItem(IMPORT_OVERWRITE_KEY) === '1'; } catch { return false; } })(),
);
const setImportOverwrite = (v: boolean) => {
  importOverwrite.value = v;
  try { localStorage.setItem(IMPORT_OVERWRITE_KEY, v ? '1' : '0'); } catch { /* 配额满：本次会话内仍生效 */ }
  // 已生成预览时立即按新选项级联勾选/取消冲突子树，避免「勾了却没选上 → 什么也没发生」的坑
  if (importPreview.value) {
    const s = new Set(importSelected.value);
    for (const id of importConflictIds.value) {
      for (const x of importSubtreeIds(id)) { if (v) s.add(x); else s.delete(x); }
    }
    importSelected.value = s;
  }
};
// 图片质量：'original' 原样落库，'compressed' 缩放+重编码。持久化，免得每次都要重新选。
const IMPORT_MODE_KEY = 'nexus_import_image_mode';
const importImageMode = ref<'original' | 'compressed'>(
  (() => { try { return localStorage.getItem(IMPORT_MODE_KEY) === 'original' ? 'original' : 'compressed'; } catch { return 'compressed'; } })(),
);
const setImportImageMode = (m: 'original' | 'compressed') => {
  importImageMode.value = m;
  try { localStorage.setItem(IMPORT_MODE_KEY, m); } catch { /* 配额满：本次会话内仍生效 */ }
};
// 导入结果摘要：导入完成后展示「进了什么 + 哪几张没成」，替代一句一闪而过的 toast
const importResult = ref<null | {
  pages: number; blocks: number; overwritten: number; reclaimed: number; recovered: number; pending: number;
  roots: Array<{ id: string; title: string; blocks: number }>;
  issues: Array<{ title: string; block: number; pageId: string; taskId: string }>;
}>(null);
// 侧边栏/正文的临时高亮：告诉用户「这批是刚进来的」「就是这一块」
const highlightPageIds = ref<Set<string>>(new Set());
const highlightTaskId = ref<string | null>(null);
let highlightTimer: ReturnType<typeof setTimeout> | null = null;
const armHighlight = () => {
  if (highlightTimer) clearTimeout(highlightTimer);
  highlightTimer = setTimeout(() => {
    highlightPageIds.value = new Set();
    highlightTaskId.value = null;
  }, 3000);
};

const openNotionImportWizard = () => {
  settingsOpen.value = false;   // 先关设置面板，避免其盖在导入向导之上
  importWizardOpen.value = true;
  importPreview.value = null;
  importGroups.value = [];
  importSelected.value = new Set();
  importConflictIds.value = new Set();
  importResult.value = null;
  importWizardMsg.value = '';
};
const closeNotionImportWizard = () => {
  importWizardOpen.value = false;
  importPreview.value = null;
  importResult.value = null;
  importLoading.value = false;
  importWizardMsg.value = '';
};
const onImportFilePicked = async (e: Event) => {
  const input = e.target as HTMLInputElement;
  const files = Array.from(input.files ?? []);
  input.value = '';
  if (files.length === 0) return;
  importLoading.value = true;
  importWizardMsg.value = files.length > 1 ? `正在解析 ${files.length} 个 ZIP…` : '正在解析 ZIP…';
  // 逐个解析（支持一次多选多个 Notion 导出 zip），按来源分组；单个失败不影响其余
  const groups: Array<{ file: string; pages: Page[]; error?: string }> = [];
  let imageFailures = 0;
  let imageVerifyFailures = 0;
  const verifyFailures: Array<{ title: string; block: number }> = [];
  for (const file of files) {
    const res = await previewNotionZip(file, { imageMode: importImageMode.value });
    if (res.ok && res.pages && res.pages.length > 0) {
      groups.push({ file: file.name, pages: res.pages });
      imageFailures += res.imageFailures ?? 0;
      imageVerifyFailures += res.imageVerifyFailures ?? 0;
      if (res.verifyFailures) verifyFailures.push(...res.verifyFailures);
    } else {
      groups.push({ file: file.name, pages: [], error: res.message || '未找到可导入内容' });
    }
  }
  const allPages = groups.flatMap((g) => g.pages);
  importLoading.value = false;
  if (allPages.length === 0) {
    importPreview.value = null;
    importGroups.value = groups;
    importWizardMsg.value = '未从所选 ZIP 解析出可导入的页面';
    return;
  }
  importPreview.value = {
    pages: allPages,
    report: [],
    imageFailures,
    imageVerifyFailures,
    verifyFailures,
    sources: groups.map((g) => ({ file: g.file, count: g.pages.length, error: g.error })),
  };
  importGroups.value = groups;
  // 文档级去重预览：标题（去大小写/空白）或「标题+内容」指纹与现有页/已选页重复的，标记「已存在」
  // 并默认不勾选——避免反复导入同一批 zip 时又默默造出副本。空标题不参与（都允许导入）。
  const seenTitles = new Set<string>();
  const seenFp = new Set<string>();
  for (const p of pages.value) {
    if (p.deletedAt) continue;
    seenTitles.add((p.title || '').trim().toLowerCase());
    seenFp.add(docFingerprint(p));
  }
  const conflict = new Set<string>();
  for (const p of allPages) {
    const t = (p.title || '').trim().toLowerCase();
    const fp = docFingerprint(p);
    if (!t) continue;                 // 空标题不参与去重（都允许导入）
    if (seenFp.has(fp) || seenTitles.has(t)) conflict.add(p.id);
    else { seenTitles.add(t); seenFp.add(fp); }
  }
  importConflictIds.value = conflict;
  // 默认勾选：同名/同指纹的冲突页及其子树默认不勾（避免反复导入同一 zip 又默默造副本）。
  // 但若开了「自动覆盖」(importOverwrite)，则反过来说——把冲突子树也一起勾上，导入时直接替换已有页。
  const defaultSel = new Set<string>();
  for (const p of allPages) {
    const inConflictTree = conflict.has(p.id) || importAncestorIds(p.id).some((a) => conflict.has(a));
    if (inConflictTree) {
      if (importOverwrite.value) defaultSel.add(p.id); // 覆盖模式：连冲突子树一起选中
      continue;
    }
    defaultSel.add(p.id);
  }
  importSelected.value = defaultSel;
  importWizardMsg.value = '';
};
// 依据 parentId 计算某页在预览树里的深度（带环保护）
const importDepth = (p: Page): number => {
  if (!importPreview.value) return 0;
  const byId = new Map(importPreview.value.pages.map((x) => [x.id, x]));
  let d = 0;
  let cur: Page | undefined = p;
  const guard = new Set<string>();
  while (cur?.parentId && byId.has(cur.parentId) && !guard.has(cur.id)) {
    guard.add(cur.id);
    d++;
    cur = byId.get(cur.parentId);
  }
  return d;
};
// 以当前预览树为准，取某页的整棵子树（含自身）。勾选/取消都要沿树级联，
// 否则「父没选、子选了」导入后 parentId 指向不存在的页 → 在侧边栏树里永远不显示。
const importSubtreeIds = (id: string): string[] => {
  const pages = importPreview.value?.pages ?? [];
  const byParent = new Map<string, Page[]>();
  for (const p of pages) {
    const k = p.parentId ?? '';
    if (!byParent.has(k)) byParent.set(k, []);
    byParent.get(k)!.push(p);
  }
  const out: string[] = [];
  const stack = [id];
  while (stack.length) {
    const cur = stack.pop()!;
    out.push(cur);
    for (const c of byParent.get(cur) ?? []) stack.push(c.id);
  }
  return out;
};
// 某页的全部祖先 id（自下而上，带环保护）
const importAncestorIds = (id: string): string[] => {
  const byId = new Map((importPreview.value?.pages ?? []).map((p) => [p.id, p]));
  const out: string[] = [];
  let cur = byId.get(id);
  const guard = new Set<string>();
  while (cur?.parentId && byId.has(cur.parentId) && !guard.has(cur.id)) {
    guard.add(cur.id);
    out.push(cur.parentId);
    cur = byId.get(cur.parentId);
  }
  return out;
};
const toggleImportSelect = (id: string) => {
  const willCheck = !importSelected.value.has(id);
  const s = new Set(importSelected.value);
  if (willCheck) {
    for (const x of importSubtreeIds(id)) s.add(x);
    // 勾子必须连祖先一起勾：只勾子页的话，导进来就是侧边栏里看不见的孤儿
    for (const a of importAncestorIds(id)) s.add(a);
  } else {
    for (const x of importSubtreeIds(id)) s.delete(x);
  }
  importSelected.value = s;
};
// 让导入的页面在侧边栏「看得见」：展开自身与整条父链 + 短暂高亮 + 滚动进视口。
// 它们被追加在私人列表末尾，不做这一步的话用户根本看不到新内容落在哪。
const revealImportedPages = (ids: string[]) => {
  if (ids.length === 0) return;
  for (const id of ids) {
    let cur = pages.value.find((p) => p.id === id);
    let guard = 0;
    while (cur && guard++ < 50) {
      cur.isExpanded = true;
      cur = cur.parentId ? pages.value.find((p) => p.id === cur!.parentId) : undefined;
    }
  }
  highlightPageIds.value = new Set(ids);
  armHighlight();
  nextTick(() => {
    document.querySelector(`[data-page-node="${ids[0]}"]`)?.scrollIntoView({ block: 'nearest' });
  });
};
// 从结果摘要跳到某个导入页
const gotoImportedPage = (id: string) => {
  closeNotionImportWizard();
  if (id) selectPage(id);
};
// 从「第 N 块没存上」跳到具体那一块并高亮
const gotoImportIssue = (iss: { pageId: string; taskId: string }) => {
  closeNotionImportWizard();
  if (!iss.pageId) return;
  selectPage(iss.pageId);
  if (!iss.taskId) return;
  nextTick(() => {
    scrollTaskIntoView(iss.taskId);
    highlightTaskId.value = iss.taskId;
    armHighlight();
  });
};
const toggleImportSelectAll = () => {
  if (!importPreview.value) return;
  importSelected.value = importSelected.value.size === importPreview.value.pages.length
    ? new Set()
    : new Set(importPreview.value.pages.map((p) => p.id));
};
const confirmNotionImport = async () => {
  if (!importPreview.value) return;
  const chosen = importPreview.value.pages.filter((p) => importSelected.value.has(p.id));
  if (chosen.length === 0) { importWizardMsg.value = '请先勾选要导入的页面'; return; }
  importLoading.value = true;
  const res = await commitImportPages(chosen, { overwriteSameTitle: importOverwrite.value, imageMode: importImageMode.value });
  importLoading.value = false;
  if (res.ok) {
    // 展开 + 高亮 + 滚动，让新内容在侧边栏里看得见
    revealImportedPages(res.importedIds);
    // 有覆盖、或有没落库的图，就留在结果面板里说清楚；全绿才直接关掉，不打扰。
    // 覆盖过也要展示：否则用户无从知道「覆盖到底生效没有」（覆盖 0 个 = 其实一份都没匹配上）。
    if (res.overwritten > 0 || res.imageVerifyFailures > 0 || res.pending > 0) {
      importResult.value = {
        pages: chosen.length,
        blocks: res.blocks,
        overwritten: res.overwritten,
        reclaimed: res.reclaimed,
        recovered: res.recovered,
        pending: res.pending,
        roots: res.roots,
        issues: res.verifyFailures,
      };
      importPreview.value = null; // 已导入：清掉预览，避免重复提交
      importGroups.value = [];
      importWizardMsg.value = '';
    } else {
      closeNotionImportWizard();
    }
    // 跳转必须用**最终落地 id**：覆盖模式下导入时的临时 id 已被旧页 id 取代，
    // 拿临时 id 去 selectPage 会命中「页面不存在」的兜底 → 表现就是跳到私人列表第一篇。
    const target = res.rootId ?? chosen[0]?.id ?? null;
    if (target) selectPage(target);
  } else {
    importWizardMsg.value = res.message;
  }
};

const openIconPicker = (pageId: string, e: MouseEvent) => {
  e.stopPropagation();
  if (iconPicker.value?.pageId === pageId) { iconPicker.value = null; return; }
  // 触屏：先收掉软键盘再打开选择器。
  // 否则正文 contenteditable 仍持有焦点，键盘不收，选择器会被顶到屏幕外。
  if (isCoarsePointer.value) {
    (document.activeElement as HTMLElement | null)?.blur();
  }
  iconPicker.value = { pageId, anchorEl: (e.currentTarget as HTMLElement) ?? null };
};

const setPageIcon = (emoji: string) => {
  if (!iconPicker.value) return;
  const p = pages.value.find((x: Page) => x.id === iconPicker.value!.pageId);
  if (p) p.icon = emoji;
  iconPicker.value = null;
};

const removePageIcon = () => {
  if (!iconPicker.value) return;
  const p = pages.value.find((x: Page) => x.id === iconPicker.value!.pageId);
  if (p) p.icon = undefined;
  iconPicker.value = null;
};

const closeIconPicker = () => { iconPicker.value = null; };

// === 页眉封面（Page Cover，对齐 Notion）===
// cover 存的是图片 URL/DataURL，或 `gradient:<id>` 标记（零存储成本的渐变色）
const coverAnchorEl = ref<HTMLElement | null>(null);
// 组合按键只在点击封面后浮出；「调整位置」是独立模式，普通模式下禁止拖动改取景。
const coverActionsVisible = ref(false);
const coverRepositioning = ref(false);
const coverApplying = ref(false);
let coverPosBefore: number | undefined;

// 切页时清掉上一页遗留的浮层状态，避免新页面一进来就带着操作条
watch(activePageId, () => {
  coverActionsVisible.value = false;
  coverRepositioning.value = false;
  coverAnchorEl.value = null;
  coverPosBefore = undefined;
});

// 本账号所有文档已经用过的图库图片 id：打开选择器时交给图库代理排除，
// 保证默认推荐的一定是「自己文档中从没出现过」的封面。随页面同步，跨设备一致。
const usedCoverPhotoIds = computed<string[]>(() =>
  pages.value
    .map((p) => p.coverMeta?.photoId)
    .filter((id): id is string => !!id),
);

const coverStyle = (cover: string) => {
  if (cover.startsWith('gradient:')) {
    const g = COVER_GRADIENTS.find((x) => x.id === cover.slice('gradient:'.length));
    return { background: g ? g.css : 'rgb(var(--panel))' };
  }
  // object-position 的 y 由 coverPos 驱动（0=顶部 100=底部），x 固定居中。
  // 默认 35 而非 50：竖构图人像的主体（脸部）通常位于画面上部，
  // 居中裁切会把头顶切掉、下半身占比过大。35 是兼顾人像与风景的经验值。
  const posY = activePage.value?.coverPos ?? 35;
  // asset: 引用需先解析成 blob: URL；未命中缓存时返回空串，
  // 由 warmAssets 异步解析后触发重渲染（模板依赖 assetUrlCache 的响应性）
  const src = isAssetRef(cover) ? resolveAssetUrl(cover) : cover;
  return {
    backgroundImage: src ? `url("${src}")` : undefined,
    backgroundSize: 'cover',
    backgroundPosition: `center ${posY}%`,
  };
};

// 封面自然尺寸：图库 / 本地上传的封面是 `asset:<id>` 引用，
// 上面的资产预热已把真实宽高写进响应式的 imageDims。
// 旧实现直接 `img.src = 'asset:xxx'` 必然加载失败，尺寸恒为 null、高度一直回落
// 到固定 240px —— 这正是「比 Notion 矮一截」的根因。
const coverNatural = computed(() => {
  const cover = activePage.value?.cover;
  if (!cover || cover.startsWith('gradient:')) return null;
  const d = imageDims[cover];
  return d && d.w > 0 && d.h > 0 ? { w: d.w, h: d.h } : null;
});

// 封面高度对齐 Notion：以视口高度为基准（约 30vh，桌面 900px 高 ≈ 270px，
// 1080p ≈ 324px），而不是按图片原始比例等比展开全出血横幅。
// 旧公式 approxW / aspect 对 16:9 图会算出 800px 再被 clamp 到 420px，
// 配合上面恒为 null 的尺寸，实际观感在 240 与 420 之间跳且多数偏矮。
// 现在只按「竖构图 / 超宽横幅」做小幅修正，高度稳定、不随图片比例剧烈跳动。
const coverHeight = computed(() => {
  const base = Math.round(Math.max(240, Math.min(340, viewportH.value * 0.3)));
  const n = coverNatural.value;
  if (!n) return base;                       // 渐变 / 尺寸尚未就绪
  const aspect = n.w / n.h;
  // 竖构图多给一点纵向空间（人像不只露头），超宽全景少一点（不浪费首屏）
  const delta = aspect < 1 ? 36 : aspect < 1.5 ? 16 : aspect > 3 ? -28 : 0;
  return Math.max(220, Math.min(380, base + delta));
});

// 拖动重新取景：把垂直拖拽距离映射到 coverPos（0~100）
const coverDragging = ref(false);
let coverDragStart: { y: number; pos: number } | null = null;
const startCoverDrag = (e: { clientY: number }) => {
  if (!activePage.value) return;
  coverDragStart = { y: e.clientY, pos: activePage.value.coverPos ?? 35 };
  coverDragging.value = true;
  const onMove = (ev: MouseEvent | TouchEvent) => {
    if (!coverDragStart) return;
    const y = 'touches' in ev && ev.touches.length > 0 ? ev.touches[0].clientY : (ev as MouseEvent).clientY;
    const dy = y - coverDragStart.y;
    // 抓取封面期间阻止页面滚动：否则触屏/触控板会把竖直拖动当成页面滚动，
    // 导致「拖不到图片底部」（手势被滚动吞掉）。
    if (ev.cancelable && 'touches' in ev) ev.preventDefault();
    // 120px 拖拽 = 全范围，兼顾精细与效率。
    // 「平移视野」手势：向下拖(dy>0) 视野下移 → 露出图片更靠下的部分 → coverPos 增大（0=顶 100=底）。
    // 即往下拖就能把视野推到图片底部，符合封面裁切器的常见直觉。
    const next = Math.max(0, Math.min(100, coverDragStart.pos + (dy / 120) * 100));
    if (activePage.value) activePage.value.coverPos = Math.round(next);
  };
  const onUp = () => {
    coverDragging.value = false;
    coverDragStart = null;
    document.removeEventListener('mousemove', onMove);
    document.removeEventListener('mouseup', onUp);
    document.removeEventListener('touchmove', onMove);
    document.removeEventListener('touchend', onUp);
  };
  document.addEventListener('mousemove', onMove);
  document.addEventListener('mouseup', onUp);
  // 抓取封面拖动期间要独占触摸手势（非 passive），由 onMove 里 preventDefault 阻止页面滚动，
  // 否则竖直拖动会被当成页面滚动，封面取景拖不到位。
  document.addEventListener('touchmove', onMove, { passive: false });
  document.addEventListener('touchend', onUp);
};

const onCoverPointerDown = (e: MouseEvent | TouchEvent) => {
  // 操作条上的按钮不启动拖动，否则点「完成 / 更改」时轻微位移会改掉取景
  const target = e.target as HTMLElement | null;
  if (target?.closest?.('.cover-action-bar')) return;
  coverActionsVisible.value = true;
  // 只有进入「调整位置」模式才允许拖动，避免点一下封面就误改构图
  if (!coverRepositioning.value) return;
  const y = 'touches' in e && e.touches.length > 0 ? e.touches[0].clientY : (e as MouseEvent).clientY;
  startCoverDrag({ clientY: y });
};

const beginCoverReposition = () => {
  coverPosBefore = activePage.value?.coverPos;
  coverRepositioning.value = true;
};
const saveCoverPosition = () => {
  coverRepositioning.value = false;
  coverActionsVisible.value = false;
  coverPosBefore = undefined;
};
const cancelCoverPosition = () => {
  if (activePage.value) activePage.value.coverPos = coverPosBefore;
  coverRepositioning.value = false;
  coverActionsVisible.value = false;
  coverPosBefore = undefined;
};

/** 无封面时的一键随机：直接从图库源应用，不弹设置面板。 */
const addRandomCover = async (e: MouseEvent) => {
  if (coverApplying.value || !activePage.value) return;
  // currentTarget 只在事件派发期间有效，await 之后再读会是 null，先同步留一份
  const anchor = (e.currentTarget as HTMLElement) ?? null;
  coverApplying.value = true;
  try {
    const result = await fetchRandomCover(usedCoverPhotoIds.value);
    if (result) { setCover(result.cover, result.meta); return; }
    // 平台未配置密钥、用户也没自填 Key、或图库暂时不可用：退回设置面板，
    // 至少还能选渐变 / 本地上传，不让按钮点了没反应。
    openCoverPickerAt(anchor);
  } catch (err) {
    console.warn('[NEXUS] 随机封面失败，回退到设置面板', err);
    openCoverPickerAt(anchor);
  } finally {
    coverApplying.value = false;
  }
};

const openCoverPickerAt = (el: HTMLElement | null) => {
  coverActionsVisible.value = false;
  coverAnchorEl.value = el;
};
// 只有点组合按键里的「更改」才打开完整设置 UI
const openCoverPicker = (e: MouseEvent) => {
  e.stopPropagation();
  openCoverPickerAt((e.currentTarget as HTMLElement) ?? null);
};
const closeCoverPicker = () => { coverAnchorEl.value = null; };
const setCover = (cover: string, meta?: CoverMeta) => {
  if (activePage.value) {
    activePage.value.cover = cover;
    // 换图时重置取景点，避免沿用上一张图的构图偏移
    activePage.value.coverPos = undefined;
    // 图库选图带来源元数据；渐变 / 上传 / 外链要清掉旧署名与「已用过」记录
    activePage.value.coverMeta = meta;
  }
  coverActionsVisible.value = false;
  coverRepositioning.value = false;
  closeCoverPicker();
};
const removeCover = () => {
  if (activePage.value) {
    activePage.value.cover = undefined;
    activePage.value.coverPos = undefined;
    activePage.value.coverMeta = undefined;
  }
  coverActionsVisible.value = false;
  coverRepositioning.value = false;
  closeCoverPicker();
};

const focusTitle = () => {
  nextTick(() => {
    const el = titleInputRef.value;
    if (!el) return;
    el.focus();
    const len = el.value.length;
    el.setSelectionRange(len, len);
  });
};

// 进入正文：优先落到第一个可编辑块，若页面无正文则自动创建首个块
const focusFirstEditableBlock = (pos: any = 'start') => {
  if (!activePage.value) return;
  const tasksList = activePage.value.tasks;
  // 跳过墓碑块：删除改为软删后它们仍留在数组里，焦点不能落到已删除的块上
  const idx = tasksList.findIndex((t: Task) => !t.deletedAt && EDITABLE_TYPES.includes(t.type));
  if (idx > -1) { setFocusConfig(tasksList[idx].id, pos); return; }
  const newId = newBlockId();
  tasksList.unshift({ id: newId, type: 'text', content: '', completed: false, indentLevel: 0 });
  setFocusConfig(newId, pos);
};

const handleTitleKeyDown = (e: KeyboardEvent) => {
  // Notion：标题处 Enter / ↓ / Tab 都会把光标送进正文
  if (e.key !== 'Enter' && e.key !== 'ArrowDown' && e.key !== 'Tab') return;
  e.preventDefault();
  (e.currentTarget as HTMLTextAreaElement).blur();
  focusFirstEditableBlock('start');
};

// === 光标引擎 ===
const setCaretPosition = (el: HTMLElement, pos: any) => {
  if (!el) return;
  const range = document.createRange(); const sel = window.getSelection();
  let charIndex = 0; let rangeFound = false;
  const traverseNodes = (node: Node) => {
    if (rangeFound) return;
    if (node.nodeType === 3) {
      const nextCharIndex = charIndex + (node.textContent?.length || 0);
      if (pos <= nextCharIndex) { range.setStart(node, pos - charIndex); range.collapse(true); rangeFound = true; }
      charIndex = nextCharIndex;
    } else { for (let i = 0; i < node.childNodes.length; i++) traverseNodes(node.childNodes[i]); }
  };
  if (pos === 'end') { range.selectNodeContents(el); range.collapse(false); } 
  else if (pos === 'start') { range.selectNodeContents(el); range.collapse(true); } 
  else { traverseNodes(el); if (!rangeFound) { range.selectNodeContents(el); range.collapse(false); } }
  sel?.removeAllRanges(); sel?.addRange(range);
};
const getCaretPosition = (el: HTMLElement) => {
  const sel = window.getSelection(); if (!sel || sel.rangeCount === 0) return 0;
  const range = sel.getRangeAt(0); const preCaretRange = range.cloneRange();
  preCaretRange.selectNodeContents(el); preCaretRange.setEnd(range.endContainer, range.endOffset);
  return preCaretRange.toString().length;
};

// === 跨块选区引擎 ===
// 每个块是独立的 contenteditable（各自一个「编辑宿主」），浏览器对跨宿主的原生选区支持不可靠：
// 实测 Chromium 下 Selection.toString() 会漏掉中间块，且拖动选中文字会被误判成块拖拽。
// 因此这里自己维护「逻辑选区」：anchor / focus 均为 { blockId, offset }，再据此重建 DOM Range。
interface SelPoint { blockId: string; offset: number }
const selAnchor = ref<SelPoint | null>(null);
const selFocus = ref<SelPoint | null>(null);
let isDragSelecting = false;
// 标记本次按下是否发生过拖动。跨块拖动时 click 会冒泡到共同祖先，
// 若不加区分会被「点击空白处新建块」的逻辑接管，导致选区被抢焦点销毁。
let pointerDragged = false;

const blockIndexOf = (id: string) => (activePage.value?.tasks ?? []).findIndex((t: Task) => t.id === id);

// 把 DOM 的 (node, offset) 归一成「块内字符偏移」
const toBlockOffset = (block: HTMLElement, node: Node, offset: number): number => {
  const r = document.createRange();
  r.selectNodeContents(block);
  try { r.setEnd(node, offset); } catch { return 0; }
  return r.toString().length;
};

// 逻辑偏移 → Range 边界（只在单一宿主内定位，避免跨宿主的不确定行为）
// 注意 offset >= 全部文本长度时必须落到「块元素的子节点末尾」而不是「最后一个文本节点的末尾」：
// 两者视觉位置相同，但 Range.cloneContents() 对后者会把夹在中间的 <a>/<b> 做部分克隆，
// 产出 `<a href="..."></a>` 这样的空标签（曾表现为「Enter 拆块后多出一个空链接」）。
const setBoundary = (range: Range, block: HTMLElement, offset: number, isStart: boolean) => {
  const walker = document.createTreeWalker(block, NodeFilter.SHOW_TEXT);
  const texts: Text[] = [];
  let total = 0;
  while (walker.nextNode()) { const t = walker.currentNode as Text; texts.push(t); total += t.length; }

  if (texts.length === 0 || offset >= total) {
    // 空块，或光标在块尾：用元素级边界
    const pos = block.childNodes.length;
    if (isStart) range.setStart(block, pos); else range.setEnd(block, pos);
    return;
  }
  let remaining = offset;
  for (const t of texts) {
    if (remaining <= t.length) {
      if (isStart) range.setStart(t, remaining); else range.setEnd(t, remaining);
      return;
    }
    remaining -= t.length;
  }
};

// 由屏幕坐标解析出 { blockId, offset }
const caretInfoFromPoint = (x: number, y: number): SelPoint | null => {
  const el = document.elementFromPoint(x, y) as HTMLElement | null;
  const block = el?.closest('.ce-block') as HTMLElement | null;
  if (!block || !block.dataset.taskId) return null;
  const blockId = block.dataset.taskId;
  const anyDoc = document as any;
  let node: Node | null = null; let offset = 0;
  if (typeof anyDoc.caretPositionFromPoint === 'function') {
    const pos = anyDoc.caretPositionFromPoint(x, y);
    if (pos) { node = pos.offsetNode; offset = pos.offset; }
  } else if (typeof anyDoc.caretRangeFromPoint === 'function') {
    const r = anyDoc.caretRangeFromPoint(x, y);
    if (r) { node = r.startContainer; offset = r.startOffset; }
  }
  if (!node || !block.contains(node)) {
    // 指针落在块的空白处：按 y 判断落在文本上方还是下方
    const rect = block.getBoundingClientRect();
    return { blockId, offset: y < rect.top + rect.height / 2 ? 0 : (block.textContent || '').length };
  }
  return { blockId, offset: toBlockOffset(block, node, offset) };
};

// 依据逻辑 anchor / focus 重建选区（自动按文档顺序校正首尾）
const applyLogicalSelection = (a: SelPoint, f: SelPoint) => {
  const elA = inputRefs.value[a.blockId]; const elF = inputRefs.value[f.blockId];
  if (!elA || !elF) return;
  const ia = blockIndexOf(a.blockId); const ifr = blockIndexOf(f.blockId);
  if (ia < 0 || ifr < 0) return;
  let s: { el: HTMLElement; off: number }; let e: { el: HTMLElement; off: number };
  if (ia === ifr) {
    s = { el: elA, off: Math.min(a.offset, f.offset) };
    e = { el: elA, off: Math.max(a.offset, f.offset) };
  } else if (ia < ifr) {
    s = { el: elA, off: a.offset }; e = { el: elF, off: f.offset };
  } else {
    s = { el: elF, off: f.offset }; e = { el: elA, off: a.offset };
  }
  const range = document.createRange();
  try {
    setBoundary(range, s.el, s.off, true);
    setBoundary(range, e.el, e.off, false);
  } catch { return; }
  const sel = window.getSelection();
  if (!sel) return;
  sel.removeAllRanges();
  sel.addRange(range);
};

// 当前是否存在跨块（或块内）非空选区
const hasTextSelection = () => {
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0 || sel.isCollapsed) return false;
  return sel.getRangeAt(0).toString().length > 0;
};

// 从当前 DOM 选区反推出逻辑端点（键盘 Shift+方向键造出的选区也走这条路）
const getLogicalSelection = (): { a: SelPoint; f: SelPoint } | null => {
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0 || sel.isCollapsed) return null;
  const r = sel.getRangeAt(0);
  const toBlock = (n: Node) => {
    const el = (n.nodeType === 3 ? n.parentElement : n as HTMLElement) as HTMLElement | null;
    return el?.closest('.ce-block') as HTMLElement | null;
  };
  const b1 = toBlock(r.startContainer); const b2 = toBlock(r.endContainer);
  if (!b1?.dataset.taskId || !b2?.dataset.taskId) return null;
  return {
    a: { blockId: b1.dataset.taskId, offset: toBlockOffset(b1, r.startContainer, r.startOffset) },
    f: { blockId: b2.dataset.taskId, offset: toBlockOffset(b2, r.endContainer, r.endOffset) },
  };
};

// 在光标处把块拆成前后两段 HTML（保留 <a>/<b>/<code> 等行内标签）。
// 注意：绝不能用 textContent 切片——那会丢掉所有行内格式。
const splitBlockAtCaret = (el: HTMLElement, offset: number): { before: string; after: string } => {
  const fragWrap = document.createElement('div');
  const cursor = document.createRange();
  setBoundary(cursor, el, offset, true);

  const beforeRange = document.createRange();
  beforeRange.selectNodeContents(el);
  try { beforeRange.setEnd(cursor.startContainer, cursor.startOffset); } catch { /* ignore */ }
  fragWrap.appendChild(beforeRange.cloneContents());

  const afterRange = document.createRange();
  afterRange.selectNodeContents(el);
  try { afterRange.setStart(cursor.endContainer, cursor.endOffset); } catch { /* ignore */ }
  const afterWrap = document.createElement('div');
  afterWrap.appendChild(afterRange.cloneContents());

  // 空片段的 innerHTML 可能是 '' 或 '<br>'，统一成 '' 便于后续判断
  const clean = (html: string) => (html === '<br>' ? '' : html);
  return { before: clean(fragWrap.innerHTML), after: clean(afterWrap.innerHTML) };
};

// 跨块选区范围：逻辑选区优先于原生 DOM 选区。
// 原生 Selection 在多个 contenteditable 宿主之间只保留首块（实测只拿到第一行），
// 所以复制/剪切/粘贴必须以 selAnchor/selFocus 为准。
interface LogicalRange { lo: SelPoint; hi: SelPoint; firstIdx: number; lastIdx: number }
const resolveLogicalRange = (): LogicalRange | null => {
  const native = getLogicalSelection();
  const a = selAnchor.value ?? native?.a;
  const f = selFocus.value ?? native?.f;
  if (!a || !f) return null;
  const ia = blockIndexOf(a.blockId); const ifr = blockIndexOf(f.blockId);
  if (ia < 0 || ifr < 0) return null;
  const lo = ia < ifr ? a : f;
  const hi = ia < ifr ? f : a;
  if (ia === ifr && lo.offset >= hi.offset) return null;
  return { lo, hi, firstIdx: Math.min(ia, ifr), lastIdx: Math.max(ia, ifr) };
};

// 跨块复制：每块的类型 / 缩进 / 完成态 / payload 一起编码。
// - text/html 用 data-nexus-* 属性携带结构化信息（粘回本应用可无损恢复块类型）
// - text/plain 加 Markdown 风格前缀（粘到 Notion / 飞书等外部应用也能看出语义）
interface ClipPart { html: string; text: string; type: string; indent: number; completed: boolean; payload?: any }
const PLAIN_PREFIX: Record<string, string> = {
  h1: '# ', h2: '## ', h3: '### ', todo: '- [ ] ', bullet: '- ', numbered: '1. ',
  quote: '> ', toggle: '▸ ', callout: '💡 ', divider: '———',
};
const encodeClipParts = (parts: ClipPart[]): { text: string; html: string } => {
  const text = parts.map((p) => {
    const prefix = p.type === 'todo' && p.completed ? '- [x] ' : (PLAIN_PREFIX[p.type] || '');
    return '  '.repeat(Math.min(p.indent, 4)) + prefix + p.text;
  }).join('\n');
  const html = parts.map((p) => {
    let attrs = ` data-nexus-type="${p.type}" data-nexus-indent="${p.indent}"`;
    if (p.type === 'todo') attrs += ` data-nexus-completed="${p.completed ? 1 : 0}"`;
    if (p.payload && Object.keys(p.payload).length) {
      attrs += ` data-nexus-payload="${encodeURIComponent(JSON.stringify(p.payload))}"`;
    }
    const inner = p.html || '<br>';
    // 结构化属性放在最内层元素上（粘回本应用时 n.innerHTML 才是纯正文，不带装饰符号）。
    // 外层用真实语义标签，粘到 Notion / Word / 飞书等外部应用也能显示列表 / 标题 / 引用。
    switch (p.type) {
      case 'h1': case 'h2': case 'h3': return `<${p.type}${attrs}>${inner}</${p.type}>`;
      case 'bullet': return `<ul><li${attrs}>${inner}</li></ul>`;
      case 'numbered': return `<ol><li${attrs}>${inner}</li></ol>`;
      case 'todo': return `<ul><li${attrs}>${p.completed ? '☑ ' : '☐ '}${inner}</li></ul>`;
      case 'quote': return `<blockquote${attrs}>${inner}</blockquote>`;
      case 'toggle': return `<details${attrs}><summary>${inner}</summary></details>`;
      case 'callout': return `<blockquote${attrs}>💡 ${inner}</blockquote>`;
      default: return `<div${attrs}>${inner}</div>`;
    }
  }).join('');
  return { text, html };
};

// 由 task 构造一条剪贴板数据：优先取 DOM 片段（保留行内格式 / 局部选区），
// 整块选择时用 rawHtml=task.content（虚拟滚动下 DOM 可能未挂载，数据才权威）。
const taskClipPart = (t: Task, el?: HTMLElement | null, from = 0, to?: number, rawHtml?: string): ClipPart => {
  let inner = '';
  const div = document.createElement('div');
  if (rawHtml !== undefined) {
    inner = rawHtml === '<br>' ? '' : rawHtml;
  } else if (el) {
    const end = to ?? (el.textContent || '').length;
    const range = document.createRange();
    setBoundary(range, el, from, true);
    setBoundary(range, el, end, false);
    const wrap = document.createElement('div');
    wrap.appendChild(range.cloneContents());
    inner = wrap.innerHTML === '<br>' ? '' : wrap.innerHTML;
  } else {
    // 非可编辑块（分割线 / 图片 / 代码块等）没有 contenteditable 宿主，用语义占位
    const raw = t.type === 'codeblock' ? (t.payload?.code || t.content || '')
      : t.type === 'image' ? '[图片]' : t.type === 'kanban' ? '[看板]' : (PLAIN_PREFIX[t.type] || '').trim();
    div.textContent = raw;
    inner = div.innerHTML;
  }
  div.innerHTML = inner;
  return {
    html: inner,
    text: div.textContent || '',
    type: t.type,
    indent: t.indentLevel || 0,
    completed: !!t.completed,
    payload: t.payload,
  };
};

const extractSelectionContent = (r: LogicalRange): { text: string; html: string } => {
  const list = activePage.value?.tasks ?? [];
  const parts: ClipPart[] = [];
  for (let i = r.firstIdx; i <= r.lastIdx && i < list.length; i++) {
    const t = list[i];
    parts.push(taskClipPart(
      t,
      inputRefs.value[t.id],
      i === r.firstIdx ? r.lo.offset : 0,
      i === r.lastIdx ? r.hi.offset : undefined,
    ));
  }
  return encodeClipParts(parts);
};

// 块选择态（Esc + ↑↓ 整块选中）：按文档顺序导出所有选中块，同样带类型 / 缩进 / payload
const selectedBlocksClip = (): { text: string; html: string } | null => {
  if (!activePage.value || !blockSelectMode.value || selectedTaskIds.value.size === 0) return null;
  const ids = selectedTaskIds.value;
  const parts = activePage.value.tasks
    .filter((t) => !t.deletedAt && ids.has(t.id))
    .map((t) => taskClipPart(t, inputRefs.value[t.id], 0, undefined, t.content));
  return parts.length ? encodeClipParts(parts) : null;
};

// 复制 / 剪切统一在 document 级处理：
// 跨块选区时浏览器可能把 copy 事件派到 body 而非块元素，元素上的 @copy 收不到；
// 同时也覆盖 Esc 的块选择态。两种来源都写「带块类型」的多行内容。
const onDocumentClipboard = (e: ClipboardEvent, cut: boolean) => {
  if (!e.clipboardData) return;
  // 输入框 / 非块编辑器的复制交给浏览器默认，避免劫持标题、搜索框等
  const t = e.target as HTMLElement | null;
  if (t?.closest?.('input, textarea, [contenteditable="true"]:not(.ce-block)')) return;
  const active = document.activeElement as HTMLElement | null;
  if (active?.closest?.('input, textarea')) return;

  if (blockSelectMode.value && selectedTaskIds.value.size > 0) {
    const clip = selectedBlocksClip();
    if (!clip) return;
    e.preventDefault();
    e.clipboardData.setData('text/plain', clip.text);
    e.clipboardData.setData('text/html', clip.html);
    if (cut) deleteSelectedBlocks();
    return;
  }

  // 文本拖选 / 键盘 Shift 选区：逻辑选区可能跨多个块
  const r = resolveLogicalRange();
  if (!r) return;
  const { text, html } = extractSelectionContent(r);
  if (!text && !html) return;
  e.preventDefault();
  e.clipboardData.setData('text/plain', text);
  e.clipboardData.setData('text/html', html);
  if (cut) deleteSelectionContents();
};

// 粘贴时解析本应用写出的 text/html；没有 data-nexus-type 就当外部富文本，返回 null
interface ClipMeta { html: string; type: string; indent: number; completed: boolean; payload?: any }
const parseClipboardHtml = (html: string): ClipMeta[] | null => {
  if (!html) return null;
  const div = document.createElement('div');
  div.innerHTML = html;
  const nodes = Array.from(div.querySelectorAll('[data-nexus-type]'));
  if (!nodes.length) return null;
  return nodes.map((n) => {
    const type = n.getAttribute('data-nexus-type') || 'text';
    const indent = Number(n.getAttribute('data-nexus-indent') || 0) || 0;
    const completed = n.getAttribute('data-nexus-completed') === '1';
    let payload: any;
    const raw = n.getAttribute('data-nexus-payload');
    if (raw) { try { payload = JSON.parse(decodeURIComponent(raw)); } catch { /* 忽略损坏的 payload */ } }
    let inner = n.innerHTML === '<br>' ? '' : n.innerHTML;
    // 去掉为外部应用加的装饰符号，粘回本应用时不会变成正文
    if (type === 'todo') inner = inner.replace(/^(☐|☑)\s?/, '');
    if (type === 'callout') inner = inner.replace(/^💡\s?/, '');
    return { html: inner, type, indent, completed, payload };
  });
};

// 兜底：有些浏览器/环境粘贴时拿不到 text/html 元数据，只能从纯文本前缀恢复类型。
// 我们复制时写出的正是这套前缀（也是 Notion/Markdown 通用写法）。
const parsePlainLine = (line: string): { type: string | null; text: string; indent: number; completed: boolean } => {
  const lead = line.match(/^([ \t]*)(.*)$/);
  const indent = lead ? Math.min(4, Math.floor(lead[1].replace(/\t/g, '  ').length / 2)) : 0;
  let s = lead ? lead[2] : line;
  let type: string | null = null;
  let completed = false;
  if (/^- \[x\]\s+/i.test(s)) { type = 'todo'; completed = true; s = s.replace(/^- \[x\]\s+/i, ''); }
  else if (/^- \[ \]\s+/.test(s)) { type = 'todo'; s = s.replace(/^- \[ \]\s+/, ''); }
  else if (/^#{1,3}\s+/.test(s)) { type = `h${(s.match(/^(#{1,3})/) as RegExpMatchArray)[1].length}`; s = s.replace(/^#{1,3}\s+/, ''); }
  else if (/^[-*]\s+/.test(s)) { type = 'bullet'; s = s.replace(/^[-*]\s+/, ''); }
  else if (/^\d+\.\s+/.test(s)) { type = 'numbered'; s = s.replace(/^\d+\.\s+/, ''); }
  else if (/^>\s+/.test(s)) { type = 'quote'; s = s.replace(/^>\s+/, ''); }
  else if (/^▸\s+/.test(s)) { type = 'toggle'; s = s.replace(/^▸\s+/, ''); }
  else if (/^💡\s+/.test(s)) { type = 'callout'; s = s.replace(/^💡\s+/, ''); }
  else if (/^———$/.test(s.trim())) { type = 'divider'; s = ''; }
  return { type, text: s, indent, completed };
};

// 键盘扩展选区：锚点沿用已有选区的起点，没有则以当前光标为锚点。
// 注意：绝不能先 focus() 再读选区——focus 会清掉选区导致锚点丢失（原 extendSelectionTo 正是踩了这个坑）。
const extendSelectionByKeyboard = (fromId: string, fromPos: number, targetId: string, targetOffset: number) => {
  let anchor = selAnchor.value;
  const stillValid = anchor && blockIndexOf(anchor.blockId) >= 0 && hasTextSelection();
  const safeAnchor: SelPoint = stillValid && anchor ? anchor : { blockId: fromId, offset: fromPos };
  const focus: SelPoint = { blockId: targetId, offset: targetOffset };
  selAnchor.value = safeAnchor; selFocus.value = focus;
  applyLogicalSelection(safeAnchor, focus);
};

// === 块删除统一走墓碑（多端同步正确性的关键） ===
// 物理 splice 删除在多端下必然「复活」：mergePages / 后端 _tasks_lww 都是「只增不减的并集」，
// 本地删掉的块只要另一端（或服务端）仍持有，下一次广播就会把它当「另一端新增的块」push 回来，
// 表现为「边删边冒出来、删不干净、另一设备内容干扰本端删除」。
// 打 deletedAt 墓碑后，删除意图随上推到达各端，合并逻辑会就地标记，不会复活。
// 注意：只改块属性不会触发 id 序列 watch，必须显式 markDirty 才会上推。
const softDeleteTasks = (ids: Set<string>): number => {
  if (!activePage.value || ids.size === 0) return 0;
  const now = Date.now();
  let n = 0;
  for (const t of activePage.value.tasks) {
    if (ids.has(t.id) && !t.deletedAt) {
      t.deletedAt = now;
      t.updatedAt = now;
      n++;
    }
  }
  if (n > 0) {
    // 墓碑不参与 prevId 链：不重写的话，后继块的 prevId 仍指向已删块，
    // 合并时 orderTasks 会把它当成断链「头节点」，导致整页顺序错乱。
    // 只就地写回 prevId 值：writePrevIds 返回的是新对象，整表替换会换掉所有块的对象
    // 引用，可能干扰正在编辑的 DOM 与响应式订阅。
    const tasks = activePage.value.tasks;
    const rewritten = writePrevIds(tasks);
    for (let i = 0; i < tasks.length; i++) tasks[i].prevId = rewritten[i].prevId;
    markStructureDirty(activePage.value.id);
  }
  return n;
};

// 删除逻辑选区覆盖的内容：中间块整块删除，首尾块保留未选中的部分并合并
const deleteSelectionContents = (): boolean => {
  const logical = getLogicalSelection();
  // 逻辑选区优先：原生 Selection 跨块时只剩首块，直接用它会砍掉后面选中的行
  const a = selAnchor.value ?? logical?.a; const f = selFocus.value ?? logical?.f;
  if (!a || !f) return false;
  if (a.blockId === f.blockId && a.offset === f.offset) return false;
  const list = activePage.value?.tasks;
  if (!list) return false;
  const ia = blockIndexOf(a.blockId); const ifr = blockIndexOf(f.blockId);
  if (ia < 0 || ifr < 0) return false;
  const lo = ia < ifr ? a : f;
  const hi = ia < ifr ? f : a;
  const firstIdx = Math.min(ia, ifr); const lastIdx = Math.max(ia, ifr);
  const firstTask = list[firstIdx]; const lastTask = list[lastIdx];
  const firstEl = inputRefs.value[firstTask.id]; const lastEl = inputRefs.value[lastTask.id];
  if (!firstEl || !lastEl) return false;

  // 块内删除（单一宿主内操作，安全）
  const cutBlock = (el: HTMLElement, from: number, to: number) => {
    const r = document.createRange();
    setBoundary(r, el, from, true);
    setBoundary(r, el, to, false);
    r.deleteContents();
    return el.innerHTML;
  };
  if (firstIdx === lastIdx) {
    cutBlock(firstEl, Math.min(lo.offset, hi.offset), Math.max(lo.offset, hi.offset));
    updateTask(firstTask.id, { content: firstEl.innerHTML });
    setFocusConfig(firstTask.id, Math.min(lo.offset, hi.offset));
  } else {
    const firstLen = (firstEl.textContent || '').length;
    cutBlock(firstEl, lo.offset, firstLen);            // 起点块：删到行尾
    cutBlock(lastEl, 0, hi.offset);                     // 终点块：删到选区末端
    const merged = firstEl.innerHTML + lastEl.innerHTML;
    updateTask(firstTask.id, { content: merged });
    // 中间块与终点块打墓碑（不物理 splice，否则会被另一端广播复活）
    softDeleteTasks(new Set(list.slice(firstIdx + 1, lastIdx + 1).map((t: Task) => t.id)));
    setFocusConfig(firstTask.id, lo.offset);
  }
  selAnchor.value = null; selFocus.value = null;
  return true;
};

// 状态同步（DOM <- 数据）
// 原本是 watch(activePage.tasks, ..., { deep: true })：每次击键都要深遍历整份 tasks
// （基准页 1418 块，逐属性登记依赖），回调还要遍历全部块做 innerHTML 比对——是击键耗时的大头之一。
// 打字路径本身是「DOM -> 数据」，并不需要回写；真正需要回写的只有「代码改了 content 却没动 DOM」
// 的场景（斜杠命令清空、@ 页面链接插入、块类型转换、撤销/恢复/远端合并），而这些块必然是已挂载的块。
// 因此只订阅「已挂载块的 content 快照」，并按下标比对，只对内容真的变了的块读一次 innerHTML。
// 上次同步时的渲染窗口。窗口滑动导致的 displayTasks 变化要跳过同步：
// 这些块是 Vue 刚渲染出来的，DOM 本来就对；而 contenteditable 的 HTML 规范化
// 会让 el.innerHTML !== task.content 恒成立 → 反复回写 → 反复触发 ResizeObserver
// → 总高度不停变 → 滚动条持续抖动。
let lastSyncWindowKey = '';
const syncDomFromTasks = (cur?: string[], prev?: string[]) => {
  nextTick(() => {
    // 用户正在编辑（某 contenteditable 持有焦点）时，DOM 即真相，不做「数据→DOM」反向回写。
    // 否则每次击键都会触发一次全量 innerHTML 序列化比对（O(n) 次强制 reflow），是输入卡顿主因。
    // 程序化/远端变更会等用户失焦后再落到 DOM，期间不回写任何块、绝不打断输入。
    // IME 组词期间整页跳过：Android WebView 的组词态下 activeElement 可能短暂不落在块上，
    // 此时回写会直接吞掉正在输入的字符（表现为「内容块里完全输不进去」）。
    if (isComposing.value) return;
    // 任一块正被编辑时整页跳过回写：输入期间零遍历、零 reflow，根治输入卡顿；
    // 也是「正在编辑的块绝不被反向回写吞字」的双保险（editingBlockId 已挡单块，
    // 此处避免每次击键都 O(n) 遍历 + 整段 innerHTML 比对带来的额外开销）。
    if (editingBlockId.value) return;
    if (document.activeElement && (document.activeElement as HTMLElement).isContentEditable) return;
    if (prev && cur) {
      const key = `${vStart.value}:${vEnd.value}`;
      if (lastSyncWindowKey !== key) { lastSyncWindowKey = key; return; }
    }
    const list = displayTasks.value;
    for (let i = 0; i < list.length; i++) {
      if (prev && cur && prev.length === cur.length && prev[i] === cur[i]) continue;
      const task = list[i];
      if (isDomEditing(task.id)) continue;
      const el = inputRefs.value[task.id];
      // 数据为空但 DOM 残留触发前缀：权威清除，不依赖聚焦/编辑状态（见 setInputRef 注释）。
      // 覆盖虚拟滚动复用、IME 迟到插入等时序，确保 content 为空的块 DOM 即时为空，
      // 而非等到失焦才由下方回写清理（即「单击才消失」的残留现象）。
      if (el && task.content === '' && el.innerHTML !== '') { el.innerHTML = ''; continue; }
      if (editingBlockId.value === task.id) continue;
      // 正聚焦的块跳过：保住用户光标（见 setInputRef 注释）。仅未聚焦块（远端合并/类型转换等）才回写。
      if (el && el.innerHTML !== task.content && EDITABLE_TYPES.includes(task.type) && document.activeElement !== el) el.innerHTML = task.content;
    }
  });
};
watch(
  () => displayTasks.value.map((t: Task) => t.content),
  (cur, prev) => syncDomFromTasks(cur, prev),
  { immediate: true }
);
// 切页：整页 DOM 重建，prev 为空则全量比对一次。
// 同时解除上一页遗留的编辑保护，否则新页的块会因「刚输入过」被跳过回填而显示空白。
watch(activePageId, () => {
  lastDomEditAt = 0;
  lastEditedBlockId = null;
  lastTouchedBlockId = null;
  editingBlockId.value = null;
  syncDomFromTasks();
});

// 设置焦点到指定行的指定位置
const setFocusConfig = (id: string | null, pos: any) => {
  focusConfig.value = { id, pos };
};

watch(focusConfig, (newVal) => {
  if (!newVal.id) return;
  const id = newVal.id;
  const attempt = (): boolean => {
    // 阅读模式 / 静默窗口内不抢焦点；返回 true 以阻止后续延迟重试再聚焦。
    if (readingMode.value) return true;
    if (Date.now() < suppressAutoFocusUntil) return true;
    const el = inputRefs.value[id];
    if (el) {
      // 移动端 onBlockFocus 传 pos=null：浏览器原生已聚焦，不再重复 focus
      // （重复 focus 会重建 IME InputConnection，打断组词/输入）。
      // 键盘导航（Enter 拆块、Backspace 合并等传 'start'/'end'）仍照常聚焦并定位光标。
      const nativeFocusOnly = isMobile.value && newVal.pos === null;
      if (!nativeFocusOnly && document.activeElement !== el) el.focus();
      if (newVal.pos !== null) setCaretPosition(el, newVal.pos);
      return true;
    }
    return false;
  };
  nextTick(() => {
    if (attempt()) return;
    // 目标块未挂载：虚拟滚动先把它滚进视口（纳入窗口并挂载）；回退模式则扩大渲染范围
    if (virtualScrolling.value) {
      scrollTaskIntoView(id);
    } else {
      const all = visibleTasks.value;
      const idx = all.findIndex((t: Task) => t.id === id);
      if (idx >= renderCount.value) renderCount.value = Math.min(idx + 1 + RENDER_CHUNK, all.length);
    }
    nextTick(() => attempt());
  });
}, { deep: true });

// === 高级交互逻辑 (Block CRUD & Nested & Multimedia) ===
const updateTask = (id: string, updates: Partial<Task>) => {
  if (!activePage.value) return;
  const task = activePage.value.tasks.find((t: Task) => t.id === id);
  if (task) {
    Object.assign(task, updates);
    // P2 Phase A：默认关闭的 Yjs 影子双写。只在正文真的被改写时写影子，
    // 且影子层内部吞掉所有异常，绝不影响 legacy pages 的提交链路。
    if (typeof updates.content === 'string') dualWriteBlock(id, updates.content);
    markDirty(activePage.value.id);   // P1：显式标记本页为脏（替代原先每页 deep watch 的隐式触发）
  }
};
const deleteTask = (id: string) => { softDeleteTasks(new Set([id])); };

// 当前「激活」的多媒体块（图片等）：用于触屏无 hover 时仍能显示操作浮层
const selectedMediaId = ref<string | null>(null);

// 图片全屏预览（触屏双击放大查看）
const previewImageUrl = ref<string | null>(null);
const openImagePreview = (url: string) => { previewImageUrl.value = url; };
const closeImagePreview = () => { previewImageUrl.value = null; };
// 放大是显式入口了，就得能顺手退出：Esc 关闭（捕获阶段拦截，避免被别的浮层逻辑抢走）
const onPreviewKeydown = (e: KeyboardEvent) => {
  if (e.key !== 'Escape') return;
  e.stopPropagation();
  closeImagePreview();
};
watch(previewImageUrl, (v) => {
  if (v) window.addEventListener('keydown', onPreviewKeydown, true);
  else window.removeEventListener('keydown', onPreviewKeydown, true);
});


// 删除块后把光标交还给相邻的可编辑块。
// 纯 deleteTask 会让光标悬空：图片/看板这类非文本块删掉后用户无处继续打字，
// 删到最后一个块时页面直接空了——这是「删图片不方便」的核心。
const deleteBlockAndFocus = (task: Task) => {
  if (!activePage.value) return;
  const list = activePage.value.tasks;
  const idx = list.findIndex((t: Task) => t.id === task.id);
  if (idx === -1) return;

  // 统一复用 softDeleteTasks：打墓碑 + 重写 prevId 链 + 标脏上推。
  // （原因见 softDeleteTasks 注释：物理删除在多端下会被另一端的旧快照复活。）
  // 不再本地删除资产：块墓碑仍引用该 asset，且其他端可能正在显示 / 回源，
  // 删本地 blob 会导致其他端破图。孤儿资产由独立的未使用清理处理。
  softDeleteTasks(new Set([task.id]));
  selectedMediaId.value = null;

  const mark = () => { if (activePage.value) markDirty(activePage.value.id); };
  // 焦点跳到前一个 / 后一个「活」的可编辑块（跳过已软删的块）
  const before = [...list.slice(0, idx)].reverse()
    .find((t: Task) => EDITABLE_TYPES.includes(t.type) && !t.deletedAt);
  if (before) { setFocusConfig(before.id, 'end'); mark(); return; }
  const after = list.slice(idx + 1)
    .find((t: Task) => EDITABLE_TYPES.includes(t.type) && !t.deletedAt);
  if (after) { setFocusConfig(after.id, 'start'); mark(); return; }

  const newId = newBlockId();
  const last = [...list].reverse().find((t: Task) => !t.deletedAt);
  list.push({ id: newId, type: 'text', content: '', completed: false, indentLevel: 0, prevId: last?.id ?? null });
  list.splice(0, list.length, ...writePrevIds(list));
  setFocusConfig(newId, 'start');
  if (activePage.value) markStructureDirty(activePage.value.id);
};
const duplicateTask = (id: string) => {
  if (!activePage.value) return;
  const idx = activePage.value.tasks.findIndex((t: Task) => t.id === id);
  if (idx !== -1) {
    const newId = newBlockId();
    const list = activePage.value.tasks;
    const source = list[idx];
    const next = list[idx + 1];
    list.splice(idx + 1, 0, { ...source, id: newId, prevId: source.id });
    if (next) next.prevId = newId;
    list.splice(0, list.length, ...writePrevIds(list));
    markStructureDirty(activePage.value.id);
  }
  actionMenuConfig.value.isOpen = false;
};
// 上下移动块（Cmd/Ctrl + Shift + ↑/↓ / 移动端菜单上移下移）
const moveBlock = (taskId: string, dir: number) => {
  if (!activePage.value) return;
  const list = activePage.value.tasks;
  // 按 id 定位原始数组索引：避免把“可见/过滤后”索引误当原始数组下标
  // （文档存在折叠块时二者不同，会导致移动错块或越界）。
  const index = list.findIndex((t: Task) => t.id === taskId);
  if (index < 0) return;
  const target = index + dir;
  if (target < 0 || target >= list.length) return;
  const [item] = list.splice(index, 1);
  list.splice(target, 0, item);
  // 顺序已变：重写整条 prevId 链，保证三端合并时块顺序一致。
  list.splice(0, list.length, ...writePrevIds(list));
  markStructureDirty(activePage.value.id);
};

// 调整块缩进层级（向右 +1 / 向左 -1）。移动端无 Tab 键盘，靠菜单按钮触发；
// 约束与桌面 Tab 完全一致：不能比上一块深超过 1 级，且不能小于 0。
const changeIndent = (task: Task, dir: 1 | -1) => {
  const list = activePage.value?.tasks ?? [];
  const index = list.findIndex((t: Task) => t.id === task.id);
  if (index < 0) return;
  const cur = task.indentLevel || 0;
  if (dir < 0) {
    if (cur > 0) updateTask(task.id, { indentLevel: cur - 1 });
  } else if (index > 0) {
    const prevTask = list[index - 1];
    const maxIndent = (prevTask.indentLevel || 0) + 1;
    if (cur < maxIndent) updateTask(task.id, { indentLevel: cur + 1 });
  }
};

// 拦截文本输入 (Markdown 与 Slash)
const handleInput = (e: Event, task: Task) => {
  // 标记 DOM 正处于用户编辑态（不依赖 focus/composition 事件），并让光标保持可见
  lastDomEditAt = Date.now();
  lastEditedBlockId = task.id;
  scheduleCaretIntoView();
  const target = e.currentTarget as HTMLElement; let htmlVal = target.innerHTML; let textVal = target.textContent || '';
  if (htmlVal === '<br>' || htmlVal === '<div><br></div>') { target.innerHTML = ''; htmlVal = ''; textVal = ''; }

  // 中文输入法组合期间只同步内容，绝不触发 Markdown 转换 / Slash 菜单，避免把未上屏的拼音当正式输入
  if (isComposing.value || (e as InputEvent).isComposing) { updateTask(task.id, { content: htmlVal }); return; }

  const normalizedText = normalizeTriggerText(textVal);
  // [[ 唤出页面链接菜单（对齐 Notion 的页面引用）
  const mentionMatch = /\[\[([^\[\]]*)$/.exec(normalizedText);
  if (mentionMatch) {
    mentionTaskId.value = task.id;
    mentionQuery.value = mentionMatch[1];
    if (mentionIndex.value >= filteredMentionPages.value.length) mentionIndex.value = 0;
    updateTask(task.id, { content: htmlVal });
    nextTick(() => { slashMenuPosition.value = (window.innerHeight - target.getBoundingClientRect().bottom < 300) ? 'top' : 'bottom'; });
    return;
  }

  // Slash 菜单：行首 / 唤起，其后内容作为过滤关键字（对齐 Notion 的搜索式斜杠菜单）
  const slashMatch = /^\/([^\n]*)$/.exec(normalizedText);
  if (slashMatch) {
    activeSlashTaskId.value = task.id;
    slashQuery.value = slashMatch[1];
    if (slashIndex.value >= filteredSlashOptions.value.length) slashIndex.value = 0;
    updateTask(task.id, { content: htmlVal });
    nextTick(() => { slashMenuPosition.value = (window.innerHeight - target.getBoundingClientRect().bottom < 300) ? 'top' : 'bottom'; });
  } else if (activeSlashTaskId.value === task.id) { activeSlashTaskId.value = null; slashQuery.value = ''; updateTask(task.id, { content: htmlVal }); }
  else if (mentionTaskId.value === task.id) { closeMention(); updateTask(task.id, { content: htmlVal }); }
  else if (normalizedText === '[] ') runShortcut('todo', task, target); else if (normalizedText === '# ') runShortcut('h1', task, target); else if (normalizedText === '## ') runShortcut('h2', task, target);
  else if (normalizedText === '### ') runShortcut('h3', task, target); else if (normalizedText === '- ') runShortcut('bullet', task, target); else if (normalizedText === '* ') runShortcut('bullet', task, target);
  else if (normalizedText === '1. ') runShortcut('numbered', task, target); else if (normalizedText === '--- ') runShortcut('divider', task, target); else if (normalizedText === '> ') runShortcut('toggle', task, target);
  else if (normalizedText === '" ') runShortcut('quote', task, target);
  else if (applyInlineMarkdown(target, task)) { /* 行内 Markdown 已转换并同步 */ }
  else updateTask(task.id, { content: htmlVal });
};

// 行内 Markdown 即时转换（对齐 Notion：敲 **粗体** / `代码` / ~~删除线~~ 当场变成富文本）
// 只改写「光标所在的那一个文本节点」，不重建 innerHTML，避免破坏块内已有的其它格式
const applyInlineMarkdown = (target: HTMLElement, task: Task): boolean => {
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0) return false;
  const range = sel.getRangeAt(0);
  if (!range.collapsed) return false;
  const node = range.endContainer;
  if (node.nodeType !== 3) return false; // 光标不在纯文本节点上时不处理
  const offset = range.endOffset;
  const before = (node.textContent || '').slice(0, offset);
  const rules: Array<[RegExp, string]> = [
    [/\*\*([^*\n]+)\*\*$/, 'strong'],
    [/~~([^~\n]+)~~$/, 'del'],
    [/`([^`\n]+)`$/, 'code'],
    [/(?<!\*)\*([^*\n]+)\*$/, 'em'],
  ];
  for (const [re, tag] of rules) {
    const m = re.exec(before);
    if (!m) continue;
    const start = offset - m[0].length;
    if (start < 0) continue;
    try {
      const r = document.createRange();
      r.setStart(node, start);
      r.setEnd(node, offset);
      r.deleteContents();
      const el = document.createElement(tag);
      el.textContent = m[1];
      r.insertNode(el);
      const after = document.createRange();
      after.setStartAfter(el); after.collapse(true);
      sel.removeAllRanges(); sel.addRange(after);
      updateTask(task.id, { content: target.innerHTML });
      return true;
    } catch { return false; }
  }
  return false;
};

// 极简 HTML 转义：粘贴进来的纯文本不能直接当 innerHTML 用
const escapeHtml = (str: string) => str.replace(/[&<>]/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;' }[c] as string));

// 把选区包进 <code>（对齐 Notion 的 Cmd/Ctrl + E 行内代码，execCommand 没有对应命令）
const wrapInlineCode = () => {
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0 || sel.isCollapsed) return;
  const range = sel.getRangeAt(0);
  const code = document.createElement('code');
  try { code.appendChild(range.extractContents()); } catch { code.textContent = range.toString(); }
  range.deleteContents();
  range.insertNode(code);
  const after = document.createRange();
  after.setStartAfter(code); after.collapse(true);
  sel.removeAllRanges(); sel.addRange(after);
};

// 块内软换行（对齐 Notion 的 Shift+Enter：只换行，不拆块）
const insertSoftBreak = () => {
  if (document.execCommand('insertLineBreak')) return;
  const sel = window.getSelection();
  if (!sel || sel.rangeCount === 0) return;
  const range = sel.getRangeAt(0);
  range.deleteContents();
  const br = document.createElement('br');
  range.insertNode(br);
  range.setStartAfter(br); range.collapse(true);
  sel.removeAllRanges(); sel.addRange(range);
};

// 把图片文件插入为独立图片块（存为独立资产，页面只留 asset: 引用），
// 并在其后补一个空文本块供继续输入。
// 粘贴与拖拽共用此函数，保证两条路径的块结构、prevId 链、焦点行为一致。
const insertImageBlock = (file: File, afterIndex: number) => {
  if (!activePage.value) return;
  void saveImageAsset(file).then((url) => {
    const list = activePage.value?.tasks;
    if (!list || !url) return;

    const imgId = newBlockId();
    const textId = newBlockId();
    const prevId = afterIndex >= 0 && afterIndex < list.length ? list[afterIndex].id : (list.length > 0 ? list[list.length - 1].id : null);
    const insertAt = Math.min(afterIndex + 1, list.length);

    list.splice(insertAt, 0,
      { id: imgId, type: 'image', content: '', completed: false, indentLevel: 0, prevId, payload: { url } },
      { id: textId, type: 'text', content: '', completed: false, indentLevel: 0, prevId: imgId },
    );
    // 重写整条链，兜底修复历史数据里缺失/错乱的 prevId
    list.splice(0, list.length, ...writePrevIds(list));
    if (activePage.value) markStructureDirty(activePage.value.id);
    setFocusConfig(textId, 'start');
    void resolveAsset(url).then((u) => { if (u) assetUrlCache[url] = u; });
  });
};

// 粘贴图片去重：浏览器 / 代理（如 Cloudflare）环境可能把「同一次图片粘贴」派发成
// 两次 paste 事件，导致一次粘贴插入两张图。按「文件名+大小+类型」在近 600ms 内去重。
let lastImagePasteSig = '';
let lastImagePasteAt = 0;

// 多行粘贴自动拆块（对齐 Notion：多行文本粘贴后按行拆成多个块）
const handlePaste = (e: ClipboardEvent, task: Task, index: number) => {
  if (!activePage.value) return;
  index = realIndexOf(task);

  // 图片粘贴：必须优先于文本分支处理。
  // 否则浏览器默认行为会把图片以 <img src="blob:..."> 内联塞进文本块，导致两个后果：
  //   1) 它不是图片块，没有删除浮层，用户很难删掉；
  //   2) blob: URL 随文档卸载失效，重启后变成破图（用户反馈「重启后还是不行」的根因）。
  // 这里转为 Base64 DataURL 并落成独立图片块，数据可持久化。
  const files = e.clipboardData?.files;
  if (files && files.length > 0) {
    const imageFile = Array.from(files).find((f: File) => f.type.startsWith('image/'));
    if (imageFile) {
      e.preventDefault();
      const sig = `${imageFile.name}|${imageFile.size}|${imageFile.type}`;
      const tnow = Date.now();
      if (sig === lastImagePasteSig && tnow - lastImagePasteAt < 600) return; // 同一次粘贴被重复派发，跳过
      lastImagePasteSig = sig;
      lastImagePasteAt = tnow;
      insertImageBlock(imageFile, index);
      return;
    }
  }

  const raw = e.clipboardData?.getData('text/plain') ?? '';
  const normalized = raw.replace(/\r\n/g, '\n').replace(/\r/g, '\n');
  // 本应用复制出的多行内容带结构化元数据；外部富文本没有，走原有继承逻辑
  const metaAll = parseClipboardHtml(e.clipboardData?.getData('text/html') ?? '');
  const sel = resolveLogicalRange();
  // 没有多行文本也没有逻辑选区：交给浏览器默认行为，保留块内富文本与原生选区
  if (normalized.indexOf('\n') === -1 && !sel) return;
  e.preventDefault();

  let lines = normalized.split('\n');
  while (lines.length > 1 && lines[lines.length - 1] === '') lines.pop(); // 丢弃末尾空行
  const meta = metaAll && metaAll.length === lines.length ? metaAll : null;
  // 没有 HTML 元数据时，从纯文本前缀恢复类型（本应用复制会写这些前缀）；
  // 完全没有类型前缀的外部纯文本仍返回 null，保持原有继承行为。
  const plain = lines.map(parsePlainLine);
  const srcs: ClipMeta[] | null = meta ?? (plain.some((p) => p.type)
    ? plain.map((p) => ({
        html: escapeHtml(p.text),
        type: p.type ?? 'text',
        indent: p.indent,
        completed: p.completed,
      }))
    : null);

  const target = e.currentTarget as HTMLElement;
  const list = activePage.value.tasks;
  let anchorTask = task;
  let insertAt = list.findIndex((t) => t.id === task.id);
  let before = '';
  let after = '';

  if (sel) {
    // 粘贴覆盖跨块选区：首尾块各自保留选区外的行内格式（用 Range 切，不用 textContent）
    anchorTask = list[sel.firstIdx];
    insertAt = sel.firstIdx;
    const firstEl = inputRefs.value[anchorTask.id];
    const lastEl = inputRefs.value[list[sel.lastIdx].id];
    before = firstEl ? splitBlockAtCaret(firstEl, sel.lo.offset).before : '';
    after = lastEl ? splitBlockAtCaret(lastEl, sel.hi.offset).after : '';
  } else {
    // 普通光标：在当前块拆成前后两段，前段接第一行、后段接最后一行
    const split = splitBlockAtCaret(target, getCaretPosition(target));
    before = split.before;
    after = split.after;
  }

  const inheritType = ['bullet', 'todo'].includes(anchorTask.type) ? anchorTask.type : 'text';
  const blocks = lines.map((line, i) => {
    // 有类型元数据（HTML 属性或纯文本前缀）就用对应内容，否则用转义后的纯文本行
    let content = srcs ? srcs[i].html : escapeHtml(line);
    if (i === 0) content = before + content;
    if (i === lines.length - 1) content = content + after;
    return content;
  });

  // 选区跨越的后续块（含终点块：其尾部已并入 after）打墓碑，避免粘贴后旧行残留
  if (sel && sel.lastIdx > sel.firstIdx) {
    softDeleteTasks(new Set(list.slice(sel.firstIdx + 1, sel.lastIdx + 1).map((t) => t.id)));
  }

  const firstSrc = srcs?.[0];
  const anchorPatch: Partial<Task> = { content: blocks[0] };
  if (firstSrc) {
    // 首块也按粘贴内容的类型/层级转换，而不是沿用目标块原来的类型
    anchorPatch.type = firstSrc.type;
    anchorPatch.completed = firstSrc.completed;
    anchorPatch.indentLevel = firstSrc.indent;
    anchorPatch.payload = firstSrc.payload ?? makePayload(firstSrc.type);
  }
  updateTask(anchorTask.id, anchorPatch);
  // 正在编辑的块会被 DOM 回写守卫跳过，这里主动同步，否则第一行只进模型不显形
  const anchorEl = inputRefs.value[anchorTask.id];
  if (anchorEl && anchorEl.innerHTML !== blocks[0]) anchorEl.innerHTML = blocks[0];

  const rest = blocks.slice(1).map((content, k) => {
    const i = k + 1;
    const m = srcs?.[i];
    const type = m?.type ?? inheritType;
    const needPayload = m ? (m.payload ?? makePayload(type)) : (type === 'text' ? undefined : makePayload(type));
    return {
      id: newBlockId(),
      type,
      content,
      completed: m?.completed ?? false,
      indentLevel: m?.indent ?? anchorTask.indentLevel ?? 0,
      payload: needPayload,
    };
  });
  list.splice(insertAt + 1, 0, ...rest);
  // 就地写回 prevId（整表替换会换掉块对象引用，干扰正在编辑的 DOM）
  const rewritten = writePrevIds(list);
  for (let i = 0; i < list.length; i++) list[i].prevId = rewritten[i].prevId;
  markStructureDirty(activePage.value.id);
  selAnchor.value = null; selFocus.value = null;
  if (rest.length > 0) setFocusConfig(rest[rest.length - 1].id, 'end');
  else setFocusConfig(anchorTask.id, 'end');
};

// 键盘高级拦截 (Tab 层级引擎 & 级联退格)
const handleKeyDown = (e: KeyboardEvent, task: Task, index: number) => {
  if (!activePage.value) return; const tasksList = activePage.value.tasks;
  index = realIndexOf(task); // 可见(已剔除折叠/墓碑)索引，用于取上/下“可见”相邻块
  // 原始数组索引：仅当文档存在折叠(隐藏)块时与 index 不同。Enter 拆分插入必须落在原始数组的
  // 正确偏移处（随后 writePrevIds 按原始数组重写 prevId 链），否则新块会插错位置——即“末尾按 Enter 异常”的根因。
  const rawIndex = tasksList.findIndex((t: Task) => t.id === task.id);

  // IME 组合期（拼音候选尚未上屏）不拦截任何按键，否则会吞掉候选词确认、方向键与换行
  if (e.isComposing || isComposing.value) return;

  // 块选择态：整块被选中后，方向键扩展选区、Enter 回到编辑、退格删除、Cmd+D 复制
  if (blockSelectMode.value) {
    if (e.key === 'ArrowUp') { e.preventDefault(); extendBlockSelection(-1); return; }
    if (e.key === 'ArrowDown') { e.preventDefault(); extendBlockSelection(1); return; }
    if (e.key === 'Escape') { e.preventDefault(); clearBlockSelection(); setFocusConfig(task.id, 'end'); return; }
    if (e.key === 'Enter') { e.preventDefault(); clearBlockSelection(); setFocusConfig(task.id, 'end'); return; }
    if (e.key === 'Backspace' || e.key === 'Delete') { e.preventDefault(); deleteSelectedBlocks(); return; }
    if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'd') { e.preventDefault(); duplicateSelectedBlocks(); return; }
    if (e.key === 'Tab') { e.preventDefault(); const sel = [...selectedTaskIds.value]; sel.forEach(id => { const t = tasksList.find((x: Task) => x.id === id); if (t) updateTask(id, { indentLevel: Math.max(0, (t.indentLevel || 0) + (e.shiftKey ? -1 : 1)) }); }); return; }
  }
  // Esc 进入块选择态（光标处无选区时）
  if (e.key === 'Escape') {
    const sel = window.getSelection();
    if (!sel || sel.toString().length === 0) { e.preventDefault(); selectSingleBlock(task.id); }
    return;
  }

  // 提及菜单拦截
  if (mentionTaskId.value === task.id) {
    const mList = filteredMentionPages.value;
    if (e.key === 'ArrowDown') { e.preventDefault(); if (mList.length) mentionIndex.value = (mentionIndex.value + 1) % mList.length; return; }
    if (e.key === 'ArrowUp') { e.preventDefault(); if (mList.length) mentionIndex.value = (mentionIndex.value - 1 + mList.length) % mList.length; return; }
    if (e.key === 'Enter') { e.preventDefault(); insertPageLink(task.id, mList[mentionIndex.value]?.id ?? null); return; }
    if (e.key === 'Escape') { e.preventDefault(); closeMention(); return; }
  }

  // Slash 拦截
  if (activeSlashTaskId.value === task.id) {
    const list = filteredSlashOptions.value;
    if (e.key === 'ArrowDown') { e.preventDefault(); if (list.length) slashIndex.value = (slashIndex.value + 1) % list.length; scrollSlashIntoView(); return; }
    if (e.key === 'ArrowUp') { e.preventDefault(); if (list.length) slashIndex.value = (slashIndex.value - 1 + list.length) % list.length; scrollSlashIntoView(); return; }
    if (e.key === 'Enter') { e.preventDefault(); if (list.length) executeSlashCommand(task.id, list[slashIndex.value].id); return; }
    if (e.key === 'Escape') { activeSlashTaskId.value = null; slashQuery.value = ''; return; }
  }

  const target = e.currentTarget as HTMLElement; const textContent = target.textContent || ''; const currentPos = getCaretPosition(target); 

  // 存在（跨块）选区时：退格 / 删除 / 可打印字符先删掉选区，再走原逻辑。
  // 否则原生行为只作用在焦点所在的单个块内，另一部分选区会残留。
  if (hasTextSelection()) {
    const isPrintable = e.key.length === 1 && !e.ctrlKey && !e.metaKey && !e.altKey;
    if (e.key === 'Backspace' || e.key === 'Delete') { e.preventDefault(); deleteSelectionContents(); return; }
    if (isPrintable) { deleteSelectionContents(); return; } // 不 preventDefault，让字符正常输入
  }

  // 撤销 / 重做：必须优先于浏览器原生 undo 拦截
  if ((e.ctrlKey || e.metaKey) && e.key.toLowerCase() === 'z') {
    e.preventDefault();
    if (e.shiftKey) redo(); else undo();
    return;
  }

  // 块级操作快捷键（对齐 Notion）
  if (e.ctrlKey || e.metaKey) {
    const k = e.key.toLowerCase();
    if (k === 'd' && !e.shiftKey) { e.preventDefault(); duplicateTask(task.id); return; }
    if (e.shiftKey && (e.key === 'ArrowUp' || e.key === 'ArrowDown')) { e.preventDefault(); moveBlock(task.id, e.key === 'ArrowUp' ? -1 : 1); return; }
    if (e.key === 'Enter' && task.type === 'todo') { e.preventDefault(); updateTask(task.id, { completed: !task.completed }); return; }
  }

  // 行内格式快捷键（对齐 Notion：Cmd/Ctrl + B / I / U / E，Cmd/Ctrl + Shift + S 删除线）
  if (e.ctrlKey || e.metaKey) {
    const key = e.key.toLowerCase();
    if (key === 'e' && !e.shiftKey && !e.altKey) {
      e.preventDefault(); wrapInlineCode(); updateTask(task.id, { content: target.innerHTML }); return;
    }
    if (key === 's' && e.shiftKey && !e.altKey) {
      e.preventDefault(); document.execCommand('strikeThrough'); updateTask(task.id, { content: target.innerHTML }); return;
    }
    const formatMap: Record<string, string> = { b: 'bold', i: 'italic', u: 'underline' };
    const cmd = formatMap[key];
    if (cmd && !e.shiftKey && !e.altKey) {
      e.preventDefault();
      document.execCommand(cmd);
      updateTask(task.id, { content: target.innerHTML });
      return;
    }
  }

  // Ctrl+A：选中所有行的所有内容
  if (e.key === 'a' && (e.ctrlKey || e.metaKey)) {
    e.preventDefault();
    const taskElements = document.querySelectorAll('.ce-block');
    if (taskElements.length > 0) {
      const firstEl = taskElements[0] as HTMLElement;
      const lastEl = taskElements[taskElements.length - 1] as HTMLElement;
      const range = document.createRange();
      const sel = window.getSelection();
      range.setStart(firstEl, 0);
      range.setEnd(lastEl, lastEl.childNodes.length);
      sel?.removeAllRanges();
      sel?.addRange(range);
    }
    return;
  }
  
  // Tab 缩进拦截引擎
  if (e.key === 'Tab') {
    e.preventDefault();
    if (e.shiftKey) {
      if ((task.indentLevel || 0) > 0) updateTask(task.id, { indentLevel: (task.indentLevel || 0) - 1 });
    } else {
      if (index > 0) {
        const prevTask = visibleTasks.value[index - 1];
        const maxIndent = (prevTask.indentLevel || 0) + 1;
        if ((task.indentLevel || 0) < maxIndent) updateTask(task.id, { indentLevel: (task.indentLevel || 0) + 1 });
      }
    }
    return;
  }

  // Enter 键：在任意位置拆分当前行为两行
  if (e.key === 'Enter') {
    e.preventDefault();

    // Notion：Shift+Enter 是块内软换行，不拆块
    if (e.shiftKey) { insertSoftBreak(); updateTask(task.id, { content: target.innerHTML }); return; }

    // Notion「逃生舱」：空的列表 / 待办块按 Enter 不再续接同类块，而是降级为普通段落
    if (textContent === '' && ['bullet', 'todo', 'numbered'].includes(task.type)) {
      updateTask(task.id, { type: 'text', completed: false });
      setFocusConfig(task.id, 'start');
      return;
    }

    const newType = ['bullet', 'todo', 'numbered'].includes(task.type) ? task.type : 'text';
    const newId = newBlockId();

    // 从 DOM 按光标位置拆分为前后两段 HTML。
    // 必须用 Range 而不是 textContent 切片，否则 <a>/<b>/<code> 等行内标签会全部丢失
    // （表现为「绑了链接的文本按 Enter 后链接消失」）。
    const { before, after } = splitBlockAtCaret(target, currentPos);

    // 更新当前行内容为光标前的部分
    updateTask(task.id, { content: before });

    // 在当前行之后插入新行，内容为光标后的部分
    tasksList.splice(rawIndex + 1, 0, {
      id: newId,
      type: newType,
      content: after,
      completed: false,
      indentLevel: task.indentLevel,
      // prevId 链：新块的「前一个」是当前块，原后继块的「前一个」变成新块。
      // 三端并发插入时靠这条链确定性重建顺序（见 useSync.orderTasks）
      prevId: task.id,
    });
    const nextBlock = tasksList[rawIndex + 2];
    if (nextBlock) updateTask(nextBlock.id, { prevId: newId });
    // 就地写回 prevId（不整表替换对象引用）：Android WebView 上正在编辑的块被
    // DOM 回写守卫（editingBlockId / isDomEditing）跳过"数据→DOM"同步，若此处
    // 换掉所有块的对象引用，旧块 DOM 保留拆分前全文、新块按 after 渲染，
    // 表现为「末尾行按 Enter 后行 block 错乱」。与粘贴路径同样采用就地写回。
    // 同时兜底修复历史数据里缺失/错乱的 prevId。
    const rewritten = writePrevIds(tasksList);
    for (let i = 0; i < tasksList.length; i++) tasksList[i].prevId = rewritten[i].prevId;
    // 结构是 LWW 最容易出错的窗口：立刻打本端 Lamport clock 并上推，
    // 不让远端广播在这几百毫秒里用旧 prevId 把行序排回去。
    markStructureDirty(activePage.value.id);

    // 光标定位到新行开头
    setFocusConfig(newId, 'start');
  } 
  // 级联退格保护 (Cascade Backspace)
  else if (e.key === 'Backspace' && currentPos === 0) {
    // 有缩进时先减少缩进
    if ((task.indentLevel || 0) > 0) {
      e.preventDefault();
      updateTask(task.id, { indentLevel: (task.indentLevel || 0) - 1 });
      return;
    }
    // Notion：正文第一个块行首退格，光标回到标题末尾（空块则先删掉再回标题）
    if (index === 0) { e.preventDefault(); if (textContent === '') deleteTask(task.id); focusTitle(); return; }
    // 无缩进且非首行时，合并到上一行末尾
    if (index > 0) {
      e.preventDefault();
      const prevTask = visibleTasks.value[index - 1];
      const prevEl = inputRefs.value[prevTask.id];
      
      // 关键：从 DOM 直接读取上一行的实际文本长度，而非响应式数据
      // 因为响应式数据可能滞后于用户输入
      const prevActualLength = prevEl ? (prevEl.textContent || '').length : 0;
      const currContentText = task.content || '';
      
      // 更新数据模型：合并内容并删除当前行
      updateTask(prevTask.id, { content: (prevTask.content || '') + currContentText });
      deleteTask(task.id);
      
      // 等待 DOM 更新后，将光标定位到上一行原始末尾位置
      requestAnimationFrame(() => {
        requestAnimationFrame(() => {
          const updatedPrevEl = inputRefs.value[prevTask.id];
          if (updatedPrevEl) {
            updatedPrevEl.focus();
            // 光标定位到按 Backspace 前上一行的实际末尾
            setCaretPosition(updatedPrevEl, prevActualLength);
          }
        });
      });
      return;
    }
    // 首行且为空时删除
    if (textContent === '') {
      e.preventDefault();
      deleteTask(task.id);
    }
  }
  // 方向键：支持 Shift 跨行选区
  else if (e.key === 'ArrowUp' || e.key === 'ArrowDown') {
    const dir = e.key === 'ArrowUp' ? -1 : 1;
    // 已有选区时以「逻辑焦点所在块」为基准继续扩展，否则连续按同一个键会原地踏步
    const focusValid = selFocus.value && blockIndexOf(selFocus.value.blockId) >= 0 && hasTextSelection();
    // baseIdx 必须与 index 同为“可见(过滤后)”索引：index 来自 realIndexOf(可见)，故焦点块也用
    // realIndexOf 取可见索引；否则 raw 与 visible 混用，折叠块存在时 targetIdx 算错、会跳到隐藏块。
    const baseIdx = focusValid ? realIndexOf({ id: selFocus.value!.blockId } as Task) : index;
    const targetIdx = baseIdx + dir;

    // Notion：第一个块按 ↑ 直接回到标题（首块无上一行，原实现会越界报错）
    if (targetIdx < 0) { if (!e.shiftKey) { e.preventDefault(); focusTitle(); } return; }
    if (targetIdx >= visibleTasks.value.length) return; // 末块(可见)无下一行，避免越界

    e.preventDefault();
    const targetId = visibleTasks.value[targetIdx].id;
    const targetEl = inputRefs.value[targetId];
    if (e.shiftKey) {
      // 跨行扩展选区：向下取目标行开头，向上取目标行末尾
      const targetOffset = dir > 0 ? 0 : (targetEl?.textContent || '').length;
      extendSelectionByKeyboard(task.id, currentPos, targetId, targetOffset);
    } else {
      selAnchor.value = null; selFocus.value = null;
      setFocusConfig(targetId, currentPos);
    }
  }
  else if (e.key === 'ArrowLeft') {
    if (currentPos === 0 && index > 0) {
      e.preventDefault();
      const targetId = visibleTasks.value[index - 1].id;
      const targetEl = inputRefs.value[targetId];
      if (e.shiftKey) {
        // 跨行扩展选区到上一行末尾
        extendSelectionByKeyboard(task.id, currentPos, targetId, (targetEl?.textContent || '').length);
      } else {
        selAnchor.value = null; selFocus.value = null;
        setFocusConfig(targetId, 'end');
      }
    }
  }
  else if (e.key === 'ArrowRight') {
    if (currentPos === textContent.length && index < tasksList.length - 1) {
      e.preventDefault();
      const targetId = tasksList[index + 1].id;
      if (e.shiftKey) {
        // 跨行扩展选区到下一行开头
        extendSelectionByKeyboard(task.id, currentPos, targetId, 0);
      } else {
        selAnchor.value = null; selFocus.value = null;
        setFocusConfig(targetId, 'start');
      }
    }
  }
};

// 各块类型的 payload 初始化
const makePayload = (newType: string) => {
  if (newType === 'codeblock') return { language: 'javascript', code: '' };
  if (newType === 'image') return { url: '' };
  if (newType === 'toggle') return { collapsed: false };
  if (newType === 'callout') return { icon: '💡' };
  if (newType === 'kanban') return { columns: [{id:'c1',title:'待办',cards:[]}, {id:'c2',title:'进行中',cards:[]}, {id:'c3',title:'已完成',cards:[]}] };
  return {};
};

// 不可编辑块（如分割线）转换后，把光标送到它的下一块，没有则新建
const focusAfterBlock = (taskId: string) => {
  if (!activePage.value) return;
  const idx = realIndexOf({ id: taskId } as Task);
  const next = activePage.value.tasks[idx + 1];
  if (next && EDITABLE_TYPES.includes(next.type)) setFocusConfig(next.id, 'start');
  else insertTask(taskId, 'below');
};

// 触发多媒体与复杂块的挂载逻辑
const executeSlashCommand = (taskId: string, newType: string) => { 
  updateTask(taskId, { type: newType, content: '', payload: makePayload(newType) }); 
  activeSlashTaskId.value = null; 
  slashQuery.value = '';
  if (EDITABLE_TYPES.includes(newType)) setFocusConfig(taskId, 'start'); 
  else focusAfterBlock(taskId);
};
const scrollSlashIntoView = () => { nextTick(() => { const el = slashItemRefs.value[slashIndex.value]; if (el) el.scrollIntoView({ block: 'nearest' }); }); };

// 多媒体功能实现
const triggerImageUpload = (taskId: string) => { document.getElementById('img-upload-' + taskId)?.click(); };
const handleImageUpload = (e: Event, taskId: string) => {
  const file = (e.target as HTMLInputElement).files?.[0];
  if (file && file.type.startsWith('image/')) {
    // 存为独立资产，页面里只留 asset: 引用——
    // Base64 会让整页广播 payload、撤销快照、localStorage 全部暴涨
    void saveImageAsset(file).then((ref) => {
      updateTask(taskId, { payload: { url: ref } });
      void resolveAsset(ref).then((u) => { if (u) assetUrlCache[ref] = u; });
    });
  }
};
// 全局拖拽拦截解析图片
const handleGlobalDrop = (e: DragEvent) => {
  if (e.dataTransfer && e.dataTransfer.files.length > 0) {
    const file = e.dataTransfer.files[0];
    if (file.type.startsWith('image/')) {
      e.preventDefault();
      insertImageBlock(file, activePage.value ? activePage.value.tasks.length - 1 : -1);
    }
  }
};

const insertTabInCode = (e: KeyboardEvent, task: Task) => {
  const target = e.target as HTMLTextAreaElement;
  const start = target.selectionStart;
  const end = target.selectionEnd;
  if(task.payload) {
     task.payload.code = task.payload.code.substring(0, start) + "  " + task.payload.code.substring(end);
     nextTick(() => { target.selectionStart = target.selectionEnd = start + 2; });
  }
};

// Kanban API
const addKanbanCard = (e: Event, _task: Task, col: any) => {
   const val = (e.target as HTMLInputElement).value;
   if(val.trim()) { col.cards.push({ id: newBlockId(), text: val }); (e.target as HTMLInputElement).value = ''; }
};
const deleteKanbanCard = (_task: Task, col: any, cardIdx: number) => {
   col.cards.splice(cardIdx, 1);
};

// === 文档内链接（对齐 Notion：点击即访问） ===
//
// 背景：块是 contenteditable，浏览器在编辑区内点击 <a> 只会放光标、不跳转，
// 所以「点链接打开」在富文本编辑器里必须自己做。规则（与 Notion 一致）：
//   1) 页内链接（[[ 插入的 a[data-page-id]）→ 应用内跳转到该页；
//   2) 外链 → 新标签打开（noopener，防 tabnabbing）；
//   3) **编辑态也「点即打开」**——要改链接文字，用方向键 / 点链接旁的空白把光标移进去，
//      而不是靠「点链接不打开」。这是 Notion 的行为，也是用户确认的对齐方式。
//   4) hover 链接浮出 Notion 式气泡：打开 / 复制链接 / 编辑 / 移除（见 linkChip）。
const openExternal = (href: string) => {
  // 优先 window.open 新标签打开；noopener 同时避免新页拿到 window.opener（防 tabnabbing）。
  // 若被环境拦截（WebView / 弹窗拦截器常在用户手势之外或 WebView 内拦掉），
  // 退化为「点击 target=_blank 的 <a>`」——多数 WebView 会委派系统浏览器打开，
  // 且绝不会让当前应用页跳走。严禁退化为 window.location.href（会把整个应用冲掉）。
  const w = window.open(href, '_blank', 'noopener,noreferrer');
  if (w) return;
  const a = document.createElement('a');
  a.href = href;
  a.target = '_blank';
  a.rel = 'noopener noreferrer';
  a.style.position = 'fixed';
  a.style.left = '-9999px';
  a.style.top = '-9999px';
  document.body.appendChild(a);
  a.click();
  a.remove();
};

// 悬停预览卡 / 移动端长按菜单（Notion 式链接卡）：提供 打开 / 复制链接 / 编辑 / 移除，
// 桌面端 hover 浮出小气泡，触屏无 hover 改成长按弹出底部菜单（见模板里的两套渲染）。
const linkChip = ref<{
  visible: boolean; x: number; y: number; href: string; pageId: string | null;
  text: string; copied: boolean; previewTitle: string; previewSnippet: string; domain: string; favicon: string;
}>({
  visible: false, x: 0, y: 0, href: '', pageId: null, text: '', copied: false,
  previewTitle: '', previewSnippet: '', domain: '', favicon: '',
});
// 当前 hover / 长按到的 <a>（非响应式，仅动作时读取），避免把 DOM 节点塞进响应式状态
let linkChipEl: HTMLAnchorElement | null = null;
// 迟一点再隐藏：鼠标从链接移到气泡上时不该立刻消失，否则按钮点不到
let linkChipTimer: number | null = null;
const hideLinkChip = () => {
  if (linkChipTimer) clearTimeout(linkChipTimer);
  linkChipTimer = window.setTimeout(() => {
    linkChip.value.visible = false;
    linkChip.value.copied = false;
    linkChipEl = null;
  }, 160);
};
const keepLinkChip = () => { if (linkChipTimer) { clearTimeout(linkChipTimer); linkChipTimer = null; } };
// 滚动后气泡位置就失效了，直接收起（capture：内容区/侧边栏滚动都能收到）
window.addEventListener('scroll', hideLinkChip, true);

// 预览卡内容：页内链接取目标页标题 + 首段文字；外链取域名 + favicon（浏览器直连站点自己的
// /favicon.ico，无需后端；取不到则回退到域名文字）。真实 OG 元信息（标题/描述/封面图）需要
// 后端代理抓取，这里不做，留给后续。
const stripHtml = (s: string): string => (s || '').replace(/<[^>]+>/g, ' ').replace(/\s+/g, ' ').trim();
const resolvePreview = (a: HTMLAnchorElement) => {
  const pageId = a.getAttribute('data-page-id');
  if (pageId) {
    const p = pages.value.find((pg) => pg.id === pageId && !pg.deletedAt);
    if (p) {
      const firstText = (p.tasks || [])
        .map((t) => stripHtml(t.content || ''))
        .find((s) => s.length > 0) || '';
      return { previewTitle: p.title || '无标题', previewSnippet: firstText.slice(0, 90), domain: '', favicon: '' };
    }
    return { previewTitle: '链接的页面已不存在', previewSnippet: '', domain: '', favicon: '' };
  }
  const href = a.getAttribute('href') || '';
  try {
    const u = new URL(href);
    const host = u.hostname.replace(/^www\./, '');
    return { previewTitle: host, previewSnippet: href, domain: host, favicon: `https://${u.hostname}/favicon.ico` };
  } catch {
    return { previewTitle: href, previewSnippet: '', domain: '', favicon: '' };
  }
};
const showLinkChipFor = (a: HTMLAnchorElement) => {
  const r = a.getBoundingClientRect();
  linkChipEl = a;
  linkChip.value = {
    visible: true,
    x: Math.round(r.left),
    y: Math.round(r.bottom + 4),
    href: a.getAttribute('href') || '',
    pageId: a.getAttribute('data-page-id'),
    text: (a.textContent || '').trim(),
    copied: false,
    ...resolvePreview(a),
  };
};
const onLinkHover = (e: MouseEvent) => {
  const a = (e.target as HTMLElement | null)?.closest?.('a') as HTMLAnchorElement | null;
  if (!a || isCoarsePointer.value) { hideLinkChip(); return; }
  // href="#" 是导入时没能解析的死链（早期版本的 Notion ZIP 导入会这样），
  // 点了只会开一个空白页，索性不提示。
  if (!a.getAttribute('data-page-id') && !(a.getAttribute('href') || '').replace('#', '')) { hideLinkChip(); return; }
  showLinkChipFor(a);
};

// === 移动端长按链接菜单 ===
// 触屏没有 hover，否则 复制/编辑/移除 在手机上完全无法触达。长按（~480ms、未滚动）即弹出
// 与桌面 hover 气泡相同的操作菜单；长按期间若发生位移视为滚动，取消。
let longPressTimer: number | null = null;
let longPressStart: { x: number; y: number } | null = null;
let suppressClickUntil = 0;   // 长按菜单弹出后，吞掉紧随其后的合成 click（限时，避免误开链接）
const onLinkTouchStart = (e: TouchEvent) => {
  if (!isCoarsePointer.value) return;
  const t = e.touches[0];
  const a = (e.target as HTMLElement | null)?.closest?.('a') as HTMLAnchorElement | null;
  if (!a) return;
  if (!a.getAttribute('data-page-id') && !(a.getAttribute('href') || '').replace('#', '')) return;
  longPressStart = { x: t.clientX, y: t.clientY };
  if (longPressTimer) clearTimeout(longPressTimer);
  longPressTimer = window.setTimeout(() => {
    suppressClickUntil = Date.now() + 700;
    showLinkChipFor(a);
  }, 480);
};
const onLinkTouchMove = (e: TouchEvent) => {
  if (!longPressStart || !longPressTimer) return;
  const t = e.touches[0];
  if (Math.abs(t.clientX - longPressStart.x) > 10 || Math.abs(t.clientY - longPressStart.y) > 10) {
    clearTimeout(longPressTimer);
    longPressTimer = null;
    longPressStart = null;
  }
};
const onLinkTouchEnd = () => {
  if (longPressTimer) { clearTimeout(longPressTimer); longPressTimer = null; }
  longPressStart = null;
};
// 长按原生会触发 contextmenu，阻止默认右键菜单 / 文字选择气泡
const onLinkContextMenu = (e: MouseEvent) => {
  const a = (e.target as HTMLElement | null)?.closest?.('a') as HTMLAnchorElement | null;
  if (a && isCoarsePointer.value) e.preventDefault();
};
const openLinkChip = () => {
  if (linkChip.value.pageId) { selectPage(linkChip.value.pageId); hideLinkChip(); return; }
  if (linkChip.value.href) openExternal(linkChip.value.href);
  hideLinkChip();
};
// 复制链接：页内链接复制「应用地址 + #pageId」，外链复制原始 href
const copyLinkChip = async () => {
  const url = linkChip.value.pageId
    ? `${location.origin}${location.pathname}#${linkChip.value.pageId}`
    : linkChip.value.href;
  try { await navigator.clipboard.writeText(url); } catch { /* 隐私模式可能失败，忽略 */ }
  linkChip.value.copied = true;
  if (linkChipTimer) clearTimeout(linkChipTimer);
  linkChipTimer = window.setTimeout(() => {
    linkChip.value.visible = false;
    linkChip.value.copied = false;
    linkChipEl = null;
  }, 1200);
};
// 编辑已有链接的 URL（行内小框，非居中大弹窗）—— 见 openEditLinkDialog
const editLinkChip = () => {
  const el = linkChipEl;
  if (!el) return;
  hideLinkChip();
  openEditLinkDialog(el);
};
// 移除链接：保留文字、去掉 <a> 包裹（与 Notion「取消链接」一致）
const unlinkChip = () => {
  const el = linkChipEl;
  if (!el) return;
  const blockEl = el.closest('.ce-block') as HTMLElement | null;
  el.replaceWith(document.createTextNode(el.textContent || ''));
  if (blockEl?.dataset.taskId) updateTask(blockEl.dataset.taskId, { content: blockEl.innerHTML });
  hideLinkChip();
};

const onContentClick = (e: MouseEvent) => {
  // 移动端长按菜单刚弹出时，系统会补发一个合成 click，吞掉它以免误开链接
  if (Date.now() < suppressClickUntil) return;
  const a = (e.target as HTMLElement | null)?.closest?.('a') as HTMLAnchorElement | null;
  if (a) {
    const pageId = a.getAttribute('data-page-id');
    // 与 Notion 一致：单击链接即打开（编辑态也开），改链接文字用方向键 / 相邻点击移入光标。
    e.preventDefault();
    e.stopPropagation();
    if (pageId) { selectPage(pageId); hideLinkChip(); return; }
    const href = a.getAttribute('href');
    // '#'/空 = 死链（早期 ZIP 导入把 Notion 页内链接压成了 #），点了只会开空白页，不动
    if (href && href !== '#') { openExternal(href); hideLinkChip(); return; }
  }
  handleEmptyClick(e);
};

const handleEmptyClick = (e: MouseEvent) => {
  if (!activePage.value) return;
  if ((e.target as HTMLElement).closest('.task-item-container') || (e.target as HTMLElement).closest('.fixed')) return;
  // 跨块拖拽选区 / 已有选区时，绝不新建块或抢焦点（click 会冒泡到本容器）
  if (pointerDragged || hasTextSelection()) return;
  const tasksList = activePage.value.tasks;
  const lastTask = [...tasksList].reverse().find((t: Task) => !t.deletedAt);
  if (lastTask && lastTask.content === '' && ['text', 'todo'].includes(lastTask.type)) setFocusConfig(lastTask.id, 'end');
  else {
    const newId = newBlockId();
    const last = [...tasksList].reverse().find((t: Task) => !t.deletedAt);
    tasksList.push({ id: newId, type: 'text', content: '', completed: false, indentLevel: 0, prevId: last?.id ?? null });
    tasksList.splice(0, tasksList.length, ...writePrevIds(tasksList));
    markStructureDirty(activePage.value.id);
    setFocusConfig(newId, 'start');
  }
};
// 点击+号按钮的处理函数（使用mousedown避免与拖拽冲突）
let insertClickHandled = false;
const onInsertMouseDown = (targetId: string, event: MouseEvent) => {
  event.preventDefault();
  event.stopPropagation();
  insertClickHandled = false;
  // 在mouseup时触发插入，避免与拖拽冲突
  const handleMouseUp = (e: MouseEvent) => {
    e.preventDefault();
    e.stopPropagation();
    if (!insertClickHandled) {
      insertClickHandled = true;
      const position = e.altKey ? 'above' : 'below';
      insertTask(targetId, position);
    }
    document.removeEventListener('mouseup', handleMouseUp);
  };
  document.addEventListener('mouseup', handleMouseUp);
};

// 在当前行的上方或下方插入新行；返回新块 id 供「+」面板接着改类型 / 落光标。
const insertTask = (targetId: string, position: 'above' | 'below' = 'below'): string | null => {
  if (!activePage.value) return null;
  const idx = activePage.value.tasks.findIndex((t: Task) => t.id === targetId);
  if (idx === -1) return null;
  const newId = newBlockId();
  const insertIdx = position === 'above' ? idx : idx + 1;
  const targetTask = activePage.value.tasks[idx];
  activePage.value.tasks.splice(insertIdx, 0, {
    id: newId,
    type: 'text',
    content: '',
    completed: false,
    indentLevel: targetTask.indentLevel || 0,
    prevId: position === 'above' ? targetTask.prevId ?? null : targetId,
  });
  // 整链重写：否则新块无 prevId 会被 orderTasks 判为 head，远端合并时行序错乱
  const list = activePage.value.tasks;
  list.splice(0, list.length, ...writePrevIds(list));
  markStructureDirty(activePage.value.id);
  // 使用 focusConfig 让新行获得焦点
  focusConfig.value = { id: newId, pos: 'start' };
  return newId;
};

// 菜单视口自适应：菜单是 fixed 浮层，靠近边缘（尤其底部/右缘）会画出可视区。
// 打开后下一帧量到真实宽高再夹取到视口内；传入 anchor（触发元素 rect）时，
// 下溢出优先翻到锚点上方（对齐 Notion：菜单完整落在界面内、不溢出、尽量不遮触发块）。
const clampActionMenuIntoViewport = (anchor?: { top: number; left: number; right: number; bottom: number }) => {
  nextTick(() => {
    const el = document.querySelector('.action-menu-popup') as HTMLElement | null;
    if (!el || !actionMenuConfig.value.isOpen) return;
    const w = el.offsetWidth, h = el.offsetHeight;
    const m = 8;
    const vw = window.innerWidth, vh = window.innerHeight;
    let { x, y } = actionMenuConfig.value;
    // 水平：右溢出 → 菜单右缘贴锚点右缘；再不行夹取到视口内
    if (x + w > vw - m && anchor) x = anchor.right - w;
    x = Math.max(m, Math.min(x, vw - w - m));
    // 垂直：下溢出 → 锚点上方放得下就翻上去；否则夹取到视口底部内
    if (y + h > vh - m) {
      const above = anchor ? anchor.top - h - 4 : -Infinity;
      y = above >= m ? above : Math.max(m, Math.min(y, vh - h - m));
    } else {
      y = Math.max(m, Math.min(y, vh - h - m));
    }
    actionMenuConfig.value = { ...actionMenuConfig.value, x: Math.round(x), y: Math.round(y) };
  });
};
// 桌面：鼠标点六点，以手柄为锚点定位，并做视口自适应（flip + clamp）
const openActionMenu = (e: MouseEvent, taskId: string) => {
  e.stopPropagation();
  menuQuery.value = '';
  menuActiveIndex.value = 0;
  const rect = (e.currentTarget as HTMLElement).getBoundingClientRect();
  actionMenuConfig.value = { isOpen: true, x: rect.left, y: rect.bottom + 4, taskId };
  clampActionMenuIntoViewport({ top: rect.top, left: rect.left, right: rect.right, bottom: rect.bottom });
  nextTick(() => menuSearchRef.value?.focus());
};
// 触屏：由 touch 坐标直接定位菜单（e.currentTarget 在 touch 事件里拿不到可靠元素），无锚点仅夹取
const openActionMenuAtTouch = (taskId: string, e: TouchEvent) => {
  e.stopPropagation();
  menuQuery.value = '';
  menuActiveIndex.value = 0;
  const t = e.touches[0] || (e.changedTouches && e.changedTouches[0]);
  if (!t) return;
  actionMenuConfig.value = { isOpen: true, x: Math.round(t.clientX), y: Math.round(t.clientY), taskId };
  clampActionMenuIntoViewport();
  nextTick(() => menuSearchRef.value?.focus());
};
const actionMenuTask = computed(() => activePage.value?.tasks.find((t: Task) => t.id === actionMenuConfig.value.taskId) ?? null);
// 当前菜单块在真实任务数组中的下标（用于上移/下移可用性判断，必须用真实 index 而非虚拟滚动窗口的 view index）
const actionMenuIndex = computed(() => {
  if (!activePage.value || !actionMenuConfig.value.taskId) return -1;
  return activePage.value.tasks.findIndex((t: Task) => t.id === actionMenuConfig.value.taskId);
});

// ===== 块操作菜单：类型白名单 + 搜索/分组 + 键盘导航（贴近 Notion） =====
const VALID_TYPES = ['text', 'h1', 'h2', 'h3', 'todo', 'bullet', 'numbered', 'toggle', 'quote', 'callout', 'divider'];
const BLOCK_GROUPS = ['基础', '列表', '结构'] as const;
const BLOCK_MENU_TYPES = [
  { type: 'text', label: '文本', icon: 'T', group: '基础', kw: 'text wenben 文本 段落' },
  { type: 'h1', label: '标题 1', icon: 'H1', group: '基础', kw: 'h1 biaoti 标题 一级' },
  { type: 'h2', label: '标题 2', icon: 'H2', group: '基础', kw: 'h2 biaoti 标题 二级' },
  { type: 'h3', label: '标题 3', icon: 'H3', group: '基础', kw: 'h3 biaoti 标题 三级' },
  { type: 'todo', label: '待办事项', icon: '[]', group: '列表', kw: 'todo daiban 待办' },
  { type: 'bullet', label: '无序列表', icon: '•', group: '列表', kw: 'bullet liebiao 无序 列表' },
  { type: 'numbered', label: '编号列表', icon: '1.', group: '列表', kw: 'numbered bianhao 编号 有序' },
  { type: 'toggle', label: '折叠列表', icon: '▸', group: '列表', kw: 'toggle zhedie 折叠' },
  { type: 'quote', label: '引用块', icon: '"', group: '结构', kw: 'quote yinyong 引用' },
  { type: 'callout', label: '标注块', icon: '💡', group: '结构', kw: 'callout biaozhu 标注' },
  { type: 'divider', label: '分割线', icon: '—', group: '结构', kw: 'divider fengexian 分割线' },
] as const;

const menuQuery = ref('');                 // 类型搜索关键字
const menuActiveIndex = ref(0);            // 键盘导航当前高亮项（扁平 navIndex）
const menuSearchRef = ref<HTMLInputElement | null>(null);

// 按搜索词过滤并按分组组织类型项；navIndex 为跨组连续的扁平序号
const filteredGroups = computed(() => {
  const q = menuQuery.value.trim().toLowerCase();
  const groups: { group: string; items: { type: string; label: string; icon: string; navIndex: number }[] }[] = [];
  let navIndex = 0;
  for (const g of BLOCK_GROUPS) {
    const items = BLOCK_MENU_TYPES
      .filter((t) => t.group === g)
      .filter((t) => !q || t.label.toLowerCase().includes(q) || t.kw.toLowerCase().includes(q))
      .map((t) => ({ type: t.type, label: t.label, icon: t.icon, navIndex: navIndex++ }));
    if (items.length) groups.push({ group: g, items });
  }
  return groups;
});
const typeNavCount = computed(() => filteredGroups.value.reduce((n, g) => n + g.items.length, 0));

// 操作项（折叠/上下移/缩进/复制/删除）；disabled 状态与底层守卫一致
const actionMenuActions = computed(() => {
  const t = actionMenuTask.value;
  const id = actionMenuConfig.value.taskId;
  const list: { key: string; label: string; icon: string; disabled?: boolean; danger?: boolean; action: () => void }[] = [];
  if (t && isCollapsible(t)) {
    list.push({ key: 'collapse', label: t.payload?.collapsed ? '展开' : '折叠', icon: '▸', action: () => { toggleCollapse(t); actionMenuConfig.value.isOpen = false; } });
  }
  list.push({ key: 'up', label: '上移', icon: '↑', disabled: actionMenuIndex.value <= 0, action: () => moveBlock(id, -1) });
  list.push({ key: 'down', label: '下移', icon: '↓', disabled: actionMenuIndex.value >= (activePage.value?.tasks.length ?? 1) - 1, action: () => moveBlock(id, 1) });
  list.push({ key: 'indentR', label: '向右缩进', icon: '→', action: () => changeIndent(t!, 1) });
  list.push({ key: 'indentL', label: '向左缩进', icon: '←', disabled: (t?.indentLevel || 0) <= 0, action: () => changeIndent(t!, -1) });
  list.push({ key: 'dup', label: '复制', icon: '', action: () => duplicateTask(id) });
  list.push({ key: 'del', label: '删除', icon: '', danger: true, action: () => { deleteBlockAndFocus(t!); actionMenuConfig.value.isOpen = false; } });
  return list;
});

// 扁平可导航项（类型 + 操作），供键盘 ↑↓/Enter 使用
const navList = computed(() => {
  const types = filteredGroups.value.flatMap((g) => g.items.map((it) => ({
    navIndex: it.navIndex, label: it.label, action: () => handleActionCommand(it.type), disabled: false, danger: false,
  })));
  const ops = actionMenuActions.value.map((a, i) => ({
    navIndex: typeNavCount.value + i, label: a.label, action: a.action, disabled: !!a.disabled, danger: !!a.danger,
  }));
  return [...types, ...ops];
});

const moveMenuActive = (dir: 1 | -1) => {
  const n = navList.value.length;
  if (n === 0) return;
  let idx = menuActiveIndex.value;
  for (let step = 0; step < n; step++) {
    idx = (idx + dir + n) % n;                       // 循环导航
    if (!navList.value[idx].disabled) break;
  }
  menuActiveIndex.value = idx;
  nextTick(() => document.querySelector(`[data-mi="${idx}"]`)?.scrollIntoView({ block: 'nearest' }));
};

const onMenuKey = (e: KeyboardEvent) => {
  if (e.key === 'Escape') { e.stopPropagation(); actionMenuConfig.value.isOpen = false; return; }
  if (e.key === 'ArrowDown') { e.preventDefault(); moveMenuActive(1); return; }
  if (e.key === 'ArrowUp') { e.preventDefault(); moveMenuActive(-1); return; }
  if (e.key === 'Enter') {
    e.preventDefault();
    const it = navList.value[menuActiveIndex.value];
    if (it && !it.disabled) it.action();
    return;
  }
  menuActiveIndex.value = 0;                         // 其它可打印字符：交给搜索框，重置高亮
};

const handleActionCommand = (type: string) => {
  if (!VALID_TYPES.includes(type)) return;          // P1：类型白名单，拦截非法/未渲染类型
  const id = actionMenuConfig.value.taskId;
  const task = activePage.value?.tasks.find((t: Task) => t.id === id);
  // 互转时合并旧 payload，保留可复用字段（callout.icon / toggle.collapsed 等）
  const payload = { ...(task?.payload ?? {}), ...makePayload(type) };
  // 转为分割线时若原块带文字内容，先把文字下移为独立文本块，避免内容被「藏进」分割线而误以为丢失
  if (type === 'divider' && task && (task.content || '').trim() !== '') {
    const moved = task.content;
    updateTask(id, { type, payload });
    insertTask(id, 'below');
    const list = activePage.value?.tasks;
    if (list) {
      const di = list.findIndex((t: Task) => t.id === id);
      const newBlock = list[di + 1];
      if (newBlock) updateTask(newBlock.id, { content: moved });
    }
    actionMenuConfig.value.isOpen = false;
    return;
  }
  updateTask(id, { type, payload });
  actionMenuConfig.value.isOpen = false;
};

// 样式与提示
const getTextClass = (task: Task) => {
  if (task.type === 'h1') return 'text-2xl font-bold font-["Rajdhani",sans-serif] text-accent/90';
  if (task.type === 'h2') return 'text-xl font-bold font-["Rajdhani",sans-serif] text-display';
  if (task.type === 'h3') return 'text-lg font-bold font-["Rajdhani",sans-serif] text-dim';
  if (task.type === 'quote') return 'italic text-warn/90';
  // 正文字号对齐 Notion 的 16px（此前 15px 偏小，和块间距放在一起显得「行散字小」）。
  if (task.type === 'toggle') return 'text-[16px] font-medium text-accent/80';
  if (task.completed && task.type === 'todo') return 'text-[16px] line-through text-dim';
  return 'text-[16px] text-display';
};
const getPlaceholder = (type: string) => { if (type === 'h1') return '标题 1'; if (type === 'h2') return '标题 2'; if (type === 'h3') return '标题 3'; if (type === 'callout') return '写点提示…'; if (type === 'text') return "输入 '/' 唤出命令菜单..."; return '...'; };

// 左槽控件对齐用的字号类。必须与 .ce-block 的字号保持一致：
// 左槽用 h-[1lh] 把控件盒限制在「首行行高」内，而 lh 单位取元素自身的
// line-height × font-size。若字号不一致，算出的行高就与文字行盒不匹配，对齐失效。
// 修改 getTextClass 的字号时，这里要同步。
const getFontSizeClass = (task: Task) => {
  if (task.type === 'h1') return 'text-2xl';
  if (task.type === 'h2') return 'text-xl';
  if (task.type === 'h3') return 'text-lg';
  return 'text-[16px]';
};

// 供 App.vue 的备份工具栏调用
defineExpose({ exportMarkdown });
</script>

<style scoped>
/* 关于浏览器原生「滚动锚定」（scroll anchoring）：
   它发现「视口上方内容高度变了」会自动挪 scrollTop，让可见内容看起来不动。
   虚拟滚动模式下必须关掉（vTop spacer 会按 VIRTUAL_QUANT 整档跳变，被误判成「上方内容变了」，
   于是反复补偿 → 静止时也持续抖动）。但当前已改为整篇挂载（virtualScrolling=false），
   没有 spacer，原生锚定反而成了好事：图片延迟加载撑高时，它能自动稳住视口，不让内容跳动。
   故这里不再写 overflow-anchor: none。若将来重新开启虚拟滚动，记得把这行加回来。 */
/* 主题化：这里全部走语义变量（定义在 src/style.css 的 [data-theme]），
   不要再写死 hex，否则换肤后这些富文本样式会「留在旧主题里」。 */
.ce-block b, .ce-block strong { color: rgb(var(--accent)); font-weight: 700; text-shadow: 0 0 var(--accent-glow-radius, 4px) rgb(var(--accent) / var(--accent-glow, 0.3)); }
.ce-block i, .ce-block em { font-style: italic; color: rgb(var(--warn)); }
.ce-block u { text-decoration: underline; text-underline-offset: 3px; text-decoration-color: rgb(var(--accent) / 0.6); }
.ce-block strike, .ce-block del { text-decoration: line-through; color: rgb(var(--dim)); opacity: 0.8; }
/* 左槽控制手柄（+号 / 拖拽点）可见性。
   用媒体查询区分设备能力，而非 JS 判断，好处是零运行时开销、且不依赖 UA 嗅探：
   - 支持真实 hover 的设备（桌面）：只跟随鼠标所在行。光标停在哪一行完全不显示，
     与 Notion 一致。此前用「hover 或聚焦」会导致光标停留行常驻手柄。
   - 无 hover 能力的设备（触屏）：hover 不可用，md+ 的大屏触屏设备退化为
     「聚焦该块时显示」（is-active）。
   - 手机（< md）：手柄槽模板已用 `hidden md:flex` 整体不渲染，避免行前 6 个点
     在聚焦时冒出并挤占正文宽度（Notion Android 形态）。块操作菜单改由键盘上方
     格式工具栏的「⋯」承接。
   注意手柄是 .task-item-container 的绝对定位子元素（left:-72px 溢出到容器外），
   CSS :hover 会覆盖溢出的后代，所以鼠标移到手柄上时手柄不会闪退。 */
.row-handles { opacity: 0; }
@media (hover: hover) and (pointer: fine) {
  .task-item-container:hover .row-handles { opacity: 1; }
}
@media (hover: none) {
  .row-handles.is-active,
  .task-item-container:focus-within .row-handles { opacity: 1; }
}

/* 浮动格式工具栏 */
.ft-btn { display: flex; align-items: center; justify-content: center; min-width: 26px; height: 26px; padding: 0 6px; border-radius: 2px; color: rgb(var(--display)); font-size: 13px; transition: background-color 0.15s, color 0.15s, transform 0.15s; }
.ft-btn:hover { background: rgb(var(--panel)); color: rgb(var(--accent)); }
/* 格式按钮的开关态与按压态都由 JS 显式控制（见 activeFormats / pressedFormat）：
   触屏 :hover/:active 会粘滞，且 pointerdown.prevent 抑制合成 mouseup，
   浏览器没有机会清掉「被按下」的观感。同一时刻只有当前格式键保持高亮。 */
.ft-btn.ft-btn--on { background: rgb(var(--accent) / 0.18); color: rgb(var(--accent)); }
.ft-btn.ft-btn--pressed { background: rgb(var(--accent) / 0.34); color: rgb(var(--accent)); transform: scale(0.94); }
@media (hover: none) {
  /* 触屏点击后 :hover 会一直粘到下一次点击，多个按钮会同时看起来被按下 */
  .ft-btn:hover { background: transparent; color: rgb(var(--display)); }
  .ft-btn.ft-btn--on:hover { background: rgb(var(--accent) / 0.18); color: rgb(var(--accent)); }
}
/* 触屏：格式工具条吸底后按钮扩到 44px 触摸目标（Material 48dp / Apple 44pt 量级）。
   keyboardInset 在布局视口收缩时恒为 0（bottom:8px 已贴键盘上沿），但在 iOS / 旧
   WebView 上会随键盘高度跳变，加过渡消除弹出动画期间工具条的跳动。 */
.format-toolbar--touch { max-width: 100vw; transition: bottom 160ms ease-out, opacity 160ms ease-out; }
/* 所有触屏浮层共用 visualViewport 驱动的 bottom/top/maxHeight；键盘弹出（点了光标）
   与收起（没点光标 / 主动收键盘）两种状态之间平滑过渡，避免窗口跳一下或被裁切。 */
.nexus-sheet, .action-menu-sheet, .nexus-search-sheet, .nexus-link-dialog {
  transition: bottom 160ms ease-out, top 160ms ease-out, max-height 160ms ease-out;
}
.format-toolbar--touch .ft-btn { min-width: 44px; height: 44px; font-size: 15px; }
.format-toolbar--touch .color-swatch { width: 36px; height: 36px; }

/* 移动端底部面板（+ / 块菜单 / Move to / 搜索）：统一触摸目标与排版，
   与 .action-menu-sheet 保持同一观感但不受其「只匹配直接子 button」的限制。 */
.nexus-sheet-row {
  display: flex; align-items: center; gap: 0.5rem; width: 100%;
  padding: 12px 16px; font-size: 14px; text-align: left;
  color: rgb(var(--display)); transition: background-color 0.15s;
  background: transparent; border: 0; cursor: pointer;
}
.nexus-sheet-row:active { background: rgb(var(--panel)); }
.nexus-sheet-row.text-danger { color: rgb(var(--danger)); }
.nexus-sheet-head {
  padding: 10px 16px 4px; font-size: 11px; letter-spacing: 0.08em;
  text-transform: uppercase; color: rgb(var(--dim));
}
.nx-icon {
  width: 24px; flex-shrink: 0; text-align: center;
  color: rgb(var(--dim)); font-family: 'JetBrains Mono', monospace; font-size: 12px;
}
/* 触屏：块操作菜单走底部面板，菜单项同样放大触摸目标 */
.action-menu-sheet > button { padding-top: 12px; padding-bottom: 12px; font-size: 15px; }
.ce-block a { color: rgb(var(--accent)); text-decoration: underline; text-underline-offset: 4px; cursor: pointer; transition: all 0.2s; }
.ce-block a:hover { text-shadow: 0 0 8px rgb(var(--accent) / var(--accent-glow, 0.3)); }
.ce-block code { background: rgb(var(--accent) / 0.08); color: rgb(var(--accent)); padding: 2px 6px; border-radius: 4px; font-family: 'JetBrains Mono', monospace; font-size: 0.9em; border: 1px solid rgb(var(--accent) / 0.15); }
.ce-block kbd { background: rgb(var(--panel)); border: 1px solid rgb(var(--line)); border-bottom: 2px solid rgb(var(--line)); padding: 2px 6px; border-radius: 3px; font-size: 0.85em; color: rgb(var(--display)); font-family: 'JetBrains Mono', monospace; }
/* 页内页面链接（[[ 插入） */
.ce-block a[data-page-id] { color: rgb(var(--accent)); text-decoration: none; border-bottom: 1px solid rgb(var(--accent) / 0.35); transition: all 0.2s; }
.ce-block a[data-page-id]:hover { background: rgb(var(--accent) / 0.1); border-bottom-color: rgb(var(--accent)); }
/* Notion 行为：占位提示只在「当前编辑的空块」或「鼠标悬停的空块」上出现，避免整页刷屏 */
.ce-block:focus:empty::before,
.task-item-container:hover .ce-block:empty::before { content: attr(data-placeholder); color: rgb(var(--dim) / 0.45); pointer-events: none; display: block; }
/* 侧栏滚动条：Notion 风格「几乎不可见」——透明轨道 + 细灰滑块，仅 hover 略加深。
   避免彩色滚动条在侧栏里像一条竖分割线（用户反馈的「割裂感」）。 */
.sidebar-scroll { scrollbar-width: thin; scrollbar-color: rgb(var(--line)) transparent; }
.sidebar-scroll::-webkit-scrollbar { width: 10px; height: 10px; }
.sidebar-scroll::-webkit-scrollbar-track { background: transparent; }
.sidebar-scroll::-webkit-scrollbar-thumb {
  background: rgb(var(--line));
  border-radius: 5px;
  border: 3px solid transparent;
  background-clip: padding-box;
}
.sidebar-scroll:hover::-webkit-scrollbar-thumb { background: rgb(var(--muted) / 0.45); background-clip: padding-box; }
.sidebar-scroll::-webkit-scrollbar-thumb:hover { background: rgb(var(--muted) / 0.65); background-clip: padding-box; }

.custom-scrollbar::-webkit-scrollbar { width: 4px; height: 4px; }
.custom-scrollbar::-webkit-scrollbar-track { background: rgb(var(--panel) / 0.3); }
.custom-scrollbar::-webkit-scrollbar-thumb { background: rgb(var(--accent) / 0.3); border-radius: 2px; }
.custom-scrollbar::-webkit-scrollbar-thumb:hover { background: rgb(var(--accent) / 0.6); }
</style>