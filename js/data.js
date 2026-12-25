(function(){
  const seed = {
    tenant:{name:"Organisasi",language:"id",currency:"IDR",theme:"green"},
    companies:[],orgUnits:[],locations:[],indicators:[],measurements:[],programs:[],activities:[],
    settings:{approval:true,notifications:true,consolidation:true,allowCompanyKpi:false},
    users:[],
    roles:[
      {name:"Administrator Holding",scope:"Holding",permissions:["Semua modul","Manajemen pengguna","Persetujuan","Kelola perusahaan","Kelola KPI","Kelola program","Pelaporan"]},
      {name:"ESG Manager",scope:"Perusahaan",permissions:["Environmental","Social","Governance","Pelaporan","Validasi data","Persetujuan"]},
      {name:"Data Contributor",scope:"Unit kerja",permissions:["Input data","Lihat indikator"]},
      {name:"Approver",scope:"Perusahaan",permissions:["Validasi data","Persetujuan","Lihat indikator"]},
      {name:"Viewer",scope:"Terbatas",permissions:["Lihat dashboard","Lihat laporan"]}
    ],
    kpiAssignments:[],orgNodes:[],formConfigs:{},workflowConfig:{stages:[{name:"Pemeriksaan",role:"ESG Manager"},{name:"Persetujuan",role:"Approver"}]},
    moduleConfigs:{},auditLog:[]
  };
  try{localStorage.removeItem("sustainability_pwa_demo_v1");sessionStorage.removeItem("sustainability_demo_session")}catch(e){}
  const KEY="sustainability_pwa_workspace_v2";
  window.SustainabilityStore={
    seed,
    load(){try{const x=localStorage.getItem(KEY);return x?JSON.parse(x):structuredClone(seed)}catch(e){return JSON.parse(JSON.stringify(seed))}},
    save(data){localStorage.setItem(KEY,JSON.stringify(data))},
    reset(){localStorage.removeItem(KEY);return this.load()},
    export(){return JSON.stringify(this.load(),null,2)},
    import(raw){const parsed=JSON.parse(raw);if(!parsed.tenant||!Array.isArray(parsed.companies))throw new Error("Format data tidak sesuai");this.save(parsed);return parsed}
  };
})();
