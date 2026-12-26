import type {MetadataRoute} from 'next';
export default function manifest():MetadataRoute.Manifest{return {name:'Sone Hmat',short_name:'Sone Hmat',description:'Meet your people at Fresher Welcome.',start_url:'/',display:'standalone',background_color:'#181a1d',theme_color:'#006d75',icons:[{src:'/logo.svg',sizes:'any',type:'image/svg+xml',purpose:'any'}]}}
