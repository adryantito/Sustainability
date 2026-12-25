(function(){
  const cfg=window.SUSTAINABILITY_BACKEND_CONFIG||{};
  let client=null, tenantId=null, user=null, timer=null;
  const configured=()=>Boolean(cfg.url&&cfg.anonKey&&window.supabase?.createClient);
  function init(){if(!configured())return false;if(!client)client=window.supabase.createClient(cfg.url,cfg.anonKey,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});return true}
  async function signIn(email,password){
    if(!init())throw new Error("Koneksi backend belum dikonfigurasi. Isi js/backend-config.js terlebih dahulu.");
    const {data,error}=await client.auth.signInWithPassword({email,password});if(error)throw error;
    user=data.user;
    const {data:members,error:me}=await client.from("tenant_memberships").select("tenant_id,role,status,tenants(id,name,industry,language)").eq("user_id",user.id).eq("status","active");
    if(me)throw me;if(!members||!members.length){await client.auth.signOut();throw new Error("Akun berhasil masuk, tetapi belum memiliki keanggotaan tenant. Minta administrator menambahkan akses.");}
    tenantId=members[0].tenant_id;
    const {data:snapshot,error:se}=await client.from("workspace_snapshots").select("payload,updated_at").eq("tenant_id",tenantId).maybeSingle();if(se)throw se;
    return {user, membership:members[0], snapshot:snapshot?.payload||null, tenant:members[0].tenants};
  }
  async function resetPassword(email){if(!init())throw new Error("Koneksi backend belum dikonfigurasi.");const {error}=await client.auth.resetPasswordForEmail(email,{redirectTo:window.location.origin+window.location.pathname});if(error)throw error;return true}
  async function signOut(){if(client)await client.auth.signOut();user=null;tenantId=null}
  async function restore(){if(!init())return null;const {data:{session}}=await client.auth.getSession();if(!session)return null;user=session.user;const {data:members,error}=await client.from("tenant_memberships").select("tenant_id,role,status,tenants(id,name,industry,language)").eq("user_id",user.id).eq("status","active");if(error)throw error;if(!members?.length)return null;tenantId=members[0].tenant_id;const {data:snapshot,error:se}=await client.from("workspace_snapshots").select("payload").eq("tenant_id",tenantId).maybeSingle();if(se)throw se;return {user,membership:members[0],snapshot:snapshot?.payload||null,tenant:members[0].tenants}}
  async function saveSnapshot(payload){if(!client||!tenantId)return;const {error}=await client.from("workspace_snapshots").upsert({tenant_id:tenantId,payload,updated_by:user?.id||null,updated_at:new Date().toISOString()},{onConflict:"tenant_id"});if(error)throw error}
  function queueSnapshot(payload,onError){if(!client||!tenantId)return;clearTimeout(timer);timer=setTimeout(()=>saveSnapshot(payload).catch(e=>onError?.(e)),900)}
  async function ping(){if(!init())return {configured:false};const {error}=await client.from("tenants").select("id").limit(1);if(error)throw error;return {configured:true,connected:true}}
  window.SustainabilityBackend={configured,signIn,signOut,restore,resetPassword,saveSnapshot,queueSnapshot,ping,getUser:()=>user,getTenantId:()=>tenantId};
})();
