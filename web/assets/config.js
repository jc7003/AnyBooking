// Supabase 連線設定（docs/02 §10）。publishable key 本來就公開在前端，權限由 RLS 控制。
// 目前指向 dev 專案；8.7 建立 prod 後改成 prod 的 URL 與 key。
window.ANYBOOKING_CONFIG = {
  supabaseUrl: "https://xvjorlbgdhtwujfaaqka.supabase.co",
  supabaseKey: "sb_publishable_xBo4UB7RBMc2vffFmr_JEw_qHm-mYhj",
  androidPackage: "com.jc7003.anybooking",
};
