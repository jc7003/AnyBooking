// 店家分享頁 /s/:shareCode（docs/09 §4.1）：查詢已公開的店家與上架中的服務並顯示。
(function () {
  "use strict";

  var config = window.ANYBOOKING_CONFIG;
  var playUrl =
    "https://play.google.com/store/apps/details?id=" + config.androidPackage;

  function $(id) {
    return document.getElementById(id);
  }

  function show(id) {
    ["share-loading", "share-missing", "share-shop"].forEach(function (s) {
      $(s).hidden = s !== id;
    });
  }

  // 與 App 的 durationText 相同：30 分鐘／1 小時／1 小時 30 分鐘
  function durationText(minutes) {
    var h = Math.floor(minutes / 60);
    var m = minutes % 60;
    if (h === 0) return m + " 分鐘";
    if (m === 0) return h + " 小時";
    return h + " 小時 " + m + " 分鐘";
  }

  function el(tag, className, text) {
    var node = document.createElement(tag);
    if (className) node.className = className;
    if (text != null) node.textContent = text; // 一律用 textContent，不插入 HTML
    return node;
  }

  function render(shop, code) {
    document.title = shop.name + "｜AnyBooking";

    if (shop.cover_path) {
      var img = $("shop-cover");
      img.src =
        config.supabaseUrl +
        "/storage/v1/object/public/shop-covers/" +
        shop.cover_path.split("/").map(encodeURIComponent).join("/");
      img.alt = shop.name;
      img.hidden = false;
    }
    $("shop-name").textContent = shop.name;
    if (shop.description) {
      $("shop-description").textContent = shop.description;
      $("shop-description").hidden = false;
    }
    if (shop.address) {
      $("shop-address").textContent = shop.address;
      $("shop-address").hidden = false;
    }

    var services = (shop.services || [])
      .filter(function (s) {
        return s.is_active;
      })
      .sort(function (a, b) {
        return a.sort_order - b.sort_order || a.name.localeCompare(b.name);
      });
    var list = $("shop-services");
    services.forEach(function (s) {
      var item = el("li", "service");
      item.appendChild(el("span", "service-name", s.name));
      var meta = durationText(s.duration_minutes);
      if (s.price != null) meta += "・NT$" + s.price;
      item.appendChild(el("span", "service-meta", meta));
      list.appendChild(item);
    });
    $("shop-services-section").hidden = services.length === 0;

    // Android：已安裝就開啟 App，沒安裝就轉到 Google Play
    if (/Android/i.test(navigator.userAgent)) {
      var open = $("open-app");
      open.href =
        "intent://anybooking.page/s/" +
        code +
        "#Intent;scheme=https;package=" +
        config.androidPackage +
        ";S.browser_fallback_url=" +
        encodeURIComponent(playUrl) +
        ";end";
      open.hidden = false;
    }
    show("share-shop");
  }

  function load() {
    var match = /^\/s\/([a-z0-9]{8})\/?$/.exec(location.pathname);
    if (!match) {
      show("share-missing");
      return;
    }
    var code = match[1];
    var url =
      config.supabaseUrl +
      "/rest/v1/shops?select=name,description,address,cover_path," +
      "services(name,duration_minutes,price,sort_order,is_active)" +
      "&share_code=eq." +
      code +
      "&is_published=eq.true&limit=1";
    fetch(url, { headers: { apikey: config.supabaseKey } })
      .then(function (res) {
        if (!res.ok) throw new Error("HTTP " + res.status);
        return res.json();
      })
      .then(function (rows) {
        if (rows.length === 0) show("share-missing");
        else render(rows[0], code);
      })
      .catch(function () {
        show("share-missing");
      });
  }

  load();
})();
