# Kazeki Market

CS2 скин худалдах, худалдан авах, арилжаалах Flutter апп.

## GitHub → Netlify Drop

1. GitHub дээр шинэ repository үүсгээд энэ хавтасны бүх файлыг (`.github` хавтсыг оруулаад) хуулж оруулна.
2. **Actions** таб → **Build web** ажил ногоон болтол 3–5 минут хүлээнэ.
3. Ажлын доод хэсгийн **Artifacts**-аас `kazeki-web`-ийг татаж аваад задлана.
4. https://app.netlify.com/drop руу задалсан хавтсыг чирж оруулна → сайтын линк гарна.

## Автоматаар нийтлэх (сонголттой)

Netlify дээр нэг удаа Drop хийсний дараа:
- Netlify → User settings → Applications → **Personal access token** үүсгэнэ.
- Сайтын Site configuration → **Site ID**-г хуулна.
- GitHub repo → Settings → Secrets and variables → Actions дээр
  `NETLIFY_AUTH_TOKEN`, `NETLIFY_SITE_ID` гэж хоёуланг нь нэмнэ.

Үүнээс хойш код өөрчлөх бүрт сайт автоматаар шинэчлэгдэнэ.
