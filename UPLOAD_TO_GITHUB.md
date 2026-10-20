# طريقة رفع مشروع iOS إلى GitHub

1. Create a NEW EMPTY repository called AniArabic-iOS on GitHub.
2. Extract this ZIP in Windows.
3. In PowerShell inside its folder containing project.yml:

```powershell
git init
git branch -M main
git add .
git commit -m "AniArabic iOS"
git remote add origin https://github.com/YOUR_USERNAME/AniArabic-iOS.git
git push -u origin main
```

4. Go to repository > Actions > Build unsigned iOS IPA > Run workflow.
5. After successful build open Artifacts > AniArabic-unsigned-IPA.

The resulting IPA is UNSIGNED and needs legitimate Apple signing before installation. The Python backend must run separately. Do not commit p12/certificates to public GitHub.
