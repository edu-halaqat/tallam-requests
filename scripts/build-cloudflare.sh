#!/usr/bin/env bash
set -euo pipefail
# Resolve one verified upstream snapshot, never the floating main branch.
root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$root"
revision="$(<upstream-tallam.lock)"
if [[ ! "$revision" =~ ^[0-9a-f]{40}$ ]]; then
  echo "upstream-tallam.lock must contain one full Git commit SHA" >&2
  exit 1
fi
rm -rf .teacher-requests-source
git init -q .teacher-requests-source
git -C .teacher-requests-source fetch --quiet --depth 1 https://github.com/edu-halaqat/edu-halaqat.github.io.git "$revision"
git -C .teacher-requests-source checkout --quiet --detach FETCH_HEAD
test "$(git -C .teacher-requests-source rev-parse HEAD)" = "$revision"
test -s .teacher-requests-source/tallam/index.html
rm -rf dist
mkdir -p dist
cp -a .teacher-requests-source/tallam/. dist/
python3 - <<'PY'
from pathlib import Path
p = Path('dist/admin/admin.js')
s = p.read_text(encoding='utf-8')
old = 'https://edu-halaqat.github.io/tallam/admin/'
if old not in s:
    raise SystemExit('Expected original teacher-admin redirect URL was not found; refusing to deploy')
s = s.replace('adminRedirectUrl: "' + old + '"', 'adminRedirectUrl: null')
s = s.replace('const redirectTo = CONFIG.adminRedirectUrl;', 'const redirectTo = new URL("admin/", window.location.origin + "/").href;')
p.write_text(s, encoding='utf-8')
PY
cp cloudflare/reset-password.html dist/reset-password.html
python3 - <<'PY'
from pathlib import Path
p=Path('dist/admin/admin.js')
s=p.read_text(encoding='utf-8')
needle='    magicLinkBtn.insertAdjacentElement("afterend", help);'
assert needle in s, 'Cannot locate login enhancements'
addition="""    const recoveryBtn = document.createElement("button");
    recoveryBtn.type = "button";
    recoveryBtn.className = "btn btn-secondary";
    recoveryBtn.style.width = "100%";
    recoveryBtn.style.marginTop = "8px";
    recoveryBtn.textContent = "نسيت كلمة المرور؟";
    help.insertAdjacentElement("afterend", recoveryBtn);
    recoveryBtn.addEventListener("click", async () => {
      const email = loginEmail.value.trim();
      if (!email || !loginEmail.checkValidity()) {
        message(loginMessage, "أدخل البريد الإلكتروني الصحيح أولًا."); return;
      }
      recoveryBtn.disabled = true;
      try {
        const redirectTo = new URL("reset-password.html", window.location.origin + "/").href;
        const { error } = await client.auth.resetPasswordForEmail(email, { redirectTo });
        if (error) throw error;
        message(loginMessage, "إذا كان البريد مسجلًا فستصلك رسالة لاستعادة كلمة المرور. افتح الرابط من الرسالة.", "success");
      } catch (error) {
        const limited = /rate limit/i.test(error?.message || "");
        message(loginMessage, limited ? "تم تجاوز حد إرسال الرسائل. انتظر ثم أعد المحاولة." : (error?.message || "تعذر إرسال رابط الاستعادة."));
      } finally { recoveryBtn.disabled = false; }
    });"""
s=s.replace(needle,needle+'\n'+addition)
p.write_text(s,encoding='utf-8')
PY

python3 - <<'PY'
from pathlib import Path
p=Path('dist/admin/admin.js')
s=p.read_text(encoding='utf-8')
s=s.replace('''    } catch (e) {
      // الاعتماد على البيانات المحلية في حال تعذر جلب الخادم التفاصيل الكاملة
    }

    const app =''','''    } catch (e) {
      detailGrid.innerHTML = '<div class="empty" style="grid-column:1/-1">تعذر تحميل التفاصيل الكاملة والمرفقات. يرجى إعادة فتح الطلب أو الضغط على تحديث. ' + escapeHtml(e?.message || "") + '</div>';
      attachmentsGrid.innerHTML = '<div class="empty">المرفقات غير متاحة حتى يكتمل تحميل تفاصيل الطلب.</div>';
      document.getElementById("detailTitle").textContent = "تعذر فتح تفاصيل الطلب";
      deleteApplicationBtn.disabled = true;
      if (whatsappRevisionBtn) whatsappRevisionBtn.disabled = true;
      currentId = null;
      return;
    }

    const app =''')
s=s.replace('''    const attachments = app.attachments || [];''','''    const attachments = Array.isArray(app.attachments) ? app.attachments : [];''')
p.write_text(s,encoding='utf-8')
p=Path('dist/admin/index.html')
s=p.read_text(encoding='utf-8')
style="""<style id="teacher-requests-compact-table">
@media(min-width:801px){
 .admin-shell{max-width:1540px}
 .applications-table{min-width:0!important;width:100%;table-layout:fixed}
 .applications-table th,.applications-table td{padding:9px 5px;font-size:.77rem;white-space:normal;overflow-wrap:anywhere;vertical-align:middle}
 .applications-table th:nth-child(1),.applications-table td:nth-child(1){width:34px}
 .applications-table th:nth-child(2),.applications-table td:nth-child(2){width:14%}
 .applications-table th:nth-child(3),.applications-table td:nth-child(3){width:16%}
 .applications-table th:nth-child(4),.applications-table td:nth-child(4){width:8%}
 .applications-table th:nth-child(5),.applications-table td:nth-child(5){width:8%}
 .applications-table th:nth-child(6),.applications-table td:nth-child(6){width:9%}
 .applications-table th:nth-child(7),.applications-table td:nth-child(7){width:14%}
 .applications-table th:nth-child(8),.applications-table td:nth-child(8){width:8%}
 .applications-table th:nth-last-child(3),.applications-table td:nth-last-child(3){width:12%}
 .applications-table td:nth-last-child(3) select{max-width:100%;font:inherit}
 .applications-table th:nth-last-child(2),.applications-table td:nth-last-child(2){display:none}
 .applications-table th:last-child,.applications-table td:last-child{width:61px;white-space:nowrap;text-align:center;position:sticky;left:0;background:#fff;z-index:2}
 .applications-table th:last-child{background:#f3f8f7;z-index:3}
 .applications-table .row-btn{padding:6px 8px}
}
@media(max-width:800px){
 .applications-table th:last-child,.applications-table td:last-child{position:sticky;left:0;background:#fff;z-index:2}
 .applications-table th:last-child{background:#f3f8f7;z-index:3}
}
</style>"""
s=s.replace('</head>',style+'\n</head>')
p.write_text(s,encoding='utf-8')
PY
# Keep attachment cards compact even with arbitrarily long percent-encoded names.
cp cloudflare/attachment-layout.css dist/admin/attachment-layout.css
cp cloudflare/attachment-filenames.js dist/admin/attachment-filenames.js
python3 - <<'PY'
from pathlib import Path
p = Path('dist/admin/index.html')
s = p.read_text(encoding='utf-8')
assert '</head>' in s and '</body>' in s, 'Cannot safely inject attachment layout'
s = s.replace('</head>', '<link rel="stylesheet" href="attachment-layout.css?v=20261018-long-filenames-v1">\n</head>', 1)
s = s.replace('</body>', '<script defer src="attachment-filenames.js?v=20261018-long-filenames-v1"></script>\n</body>', 1)
p.write_text(s, encoding='utf-8')
PY
test -s dist/admin/attachment-layout.css
test -s dist/admin/attachment-filenames.js
touch dist/.nojekyll
test -s dist/index.html
test -s dist/admin/index.html
test -s dist/admin/admin.js
node --check dist/admin/admin.js
grep -Fq 'id="exportSelectedTeacherPages"' dist/admin/index.html
grep -Fq 'function renderTeacherPage(' dist/admin/admin.js
grep -Fq 'teacher-letterhead-v3' dist/admin/index.html
grep -Fq 'association-letterhead.jpg' dist/admin/admin.js
grep -Fq 'Doran-Bold.ttf' dist/admin/admin.js
grep -Fq 'Alyamama-Regular.ttf' dist/admin/admin.js
for asset in association-letterhead.jpg Doran-Bold.ttf Alyamama-Regular.ttf Alyamama-Bold.ttf; do
  test -s "dist/assets/teacher-report/$asset"
done
# Record only public revision hashes so the live Cloudflare build can be verified.
config_revision="${CF_PAGES_COMMIT_SHA:-$(git rev-parse HEAD)}"
if [[ ! "$config_revision" =~ ^[0-9a-f]{40}$ ]]; then
  echo "Invalid portal build revision" >&2
  exit 1
fi
printf '{"format":1,"channel":"cloudflare-pages","portal_revision":"%s","upstream_revision":"%s"}\n' \
  "$config_revision" "$revision" > dist/portal-release.json
echo "Teacher requests website ready in dist/"
