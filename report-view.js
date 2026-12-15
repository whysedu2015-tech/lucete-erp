// 학습 리포트 화면 (관리 페이지 미리보기 · 학부모 앱 공용)
// d: { academy, student, cls, from, to, title, kind:'month'|'level', att:{days,present,absent,makeupDone},
//      items:[{name, kind:'score'|'check', my, avg, pass, rate(수행률%), retests, note}], trend:[{m:'10월', my, avg}], comment:{good, need, next}, sign, sentAt }
function renderReport(d) {
  const esc = s => String(s ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
  const md = s => { const t = new Date(s + 'T00:00:00'); return `${t.getMonth() + 1}/${t.getDate()}`; };
  const rate = d.att.days ? Math.round(d.att.present / d.att.days * 100) : 0;
  const val = it => it.kind === 'score' ? it.my : it.rate;
  const diff = it => it.kind === 'score' && it.avg != null ? Math.round((it.my - it.avg) * 10) / 10 : null;
  const row = it => { const df = diff(it), low = it.kind === 'score' ? (it.pass != null && it.my < it.pass) : it.rate < 80;
    return `<div class="r2-row">
      <div class="r2-name">${esc(it.name)}${it.retests ? `<span class="r2-tag w">재시 ${it.retests}회</span>` : ''}</div>
      <div class="r2-val ${low ? 'r' : ''}">${it.kind === 'score' ? `<b>${it.my}</b><small> / 100</small>` : `<b>${it.rate}%</b><small> 수행</small>`}</div>
      <div class="r2-avg">${it.kind === 'score' && it.avg != null ? `학원 평균 ${it.avg}${df != null ? ` <em class="${df >= 0 ? 'up' : 'dn'}">${df >= 0 ? '▲' : '▼'}${Math.abs(df)}</em>` : ''}` : it.avg != null ? `학원 평균 ${it.avg}%` : ''}</div>
      ${it.note ? `<div class="r2-note">${esc(it.note)}</div>` : ''}</div>`; };
  const W = 100, chart = () => `<div class="r2-chart">${d.items.map(it => `<div class="r2-cr"><span>${esc(it.name)}</span>
      <div class="r2-track"><i class="me" style="width:${Math.min(W, val(it))}%"></i>${it.avg != null ? `<i class="av" style="left:${Math.min(W, it.avg)}%"></i>` : ''}</div><b>${val(it)}${it.kind === 'check' ? '%' : ''}</b></div>`).join('')}</div>
    <div class="r2-legend"><span><i class="me"></i>${esc(d.student)}</span><span><i class="av"></i>같은 레벨 학원 평균</span></div>`;
  const trend = () => { if (!d.trend || d.trend.length < 2) return '';
    const xs = d.trend.length, px = i => 30 + i * (260 / (xs - 1)), py = v => 110 - (v - 50) * 2;
    const line = k => d.trend.map((t, i) => `${i ? 'L' : 'M'}${px(i)},${py(t[k])}`).join(' ');
    return `<h3>달마다 평균 점수</h3><svg viewBox="0 0 320 130" class="r2-trend">
      ${[60, 80, 100].map(v => `<line x1="24" x2="300" y1="${py(v)}" y2="${py(v)}" class="g"/><text x="0" y="${py(v) + 4}">${v}</text>`).join('')}
      <path d="${line('avg')}" class="av"/><path d="${line('my')}" class="me"/>
      ${d.trend.map((t, i) => `<circle cx="${px(i)}" cy="${py(t.my)}" r="4" class="me"/><text x="${px(i)}" y="${py(t.my) - 9}" text-anchor="middle" class="v">${t.my}</text><text x="${px(i)}" y="128" text-anchor="middle">${esc(t.m)}</text>`).join('')}</svg>`; };
  return `<div class="rp r2">
  <div class="rp-head">
    <img src="${d.logo || 'assets/logo-white.png'}" alt="LUCETE" class="rp-logo">
    <div class="rp-kicker">${esc(d.academy)}</div>
    <h1>${esc(d.title)}</h1>
    <div class="rp-who"><b>${esc(d.student)}</b> · ${esc(d.cls)} · ${md(d.from)} ~ ${md(d.to)}</div>
  </div>
  <section class="rp-card">
    <h2>출결</h2>
    <div class="rp-stats">
      <div><span>출석률</span><b class="${rate >= 90 ? 'g' : rate >= 75 ? '' : 'r'}">${rate}%</b></div>
      <div><span>수업일</span><b>${d.att.days}일</b></div><div><span>출석</span><b>${d.att.present}일</b></div>
      <div><span>결석</span><b class="${d.att.absent ? 'r' : ''}">${d.att.absent}일</b></div>
    </div>
    <div class="rp-meter"><div style="width:${rate}%"></div></div>
    <p class="rp-note">${d.att.absent ? `결석 ${d.att.absent}회 중 보강 ${d.att.makeupDone}회 완료` : '이번 기간 결석 없이 모두 출석했어요.'}</p>
  </section>
  <section class="rp-card">
    <h2>수행 기록</h2>
    <p class="r2-sub">시험은 내 평균 점수 / 100점 · 같은 레벨 학원 평균, 과제는 수행률이에요.</p>
    ${d.items.length ? d.items.map(row).join('') : '<p class="rp-note">이 기간에 기록된 수행 항목이 없어요.</p>'}
  </section>
  ${d.items.length ? `<section class="rp-card">
    <h2>한눈에 보기</h2>
    ${chart()}${trend()}
  </section>` : ''}
  <section class="rp-card rp-comment">
    <h2>선생님 코멘트</h2>
    ${d.comment.good ? `<div class="r2-cm"><h4>👍 잘한 점</h4><p>${esc(d.comment.good).replace(/\n/g, '<br>')}</p></div>` : ''}
    ${d.comment.need ? `<div class="r2-cm"><h4>💪 더 노력할 점</h4><p>${esc(d.comment.need).replace(/\n/g, '<br>')}</p></div>` : ''}
    ${d.comment.next ? `<div class="r2-cm"><h4>🎯 다음 목표</h4><p>${esc(d.comment.next).replace(/\n/g, '<br>')}</p></div>` : ''}
    <div class="rp-sign">${esc(d.sign || d.academy)}</div>
  </section>
  <div class="rp-foot">${esc(d.academy)}${d.sentAt ? ' · ' + esc(d.sentAt) : ''}</div>
</div>`;
}
