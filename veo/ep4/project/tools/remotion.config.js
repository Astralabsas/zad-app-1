const {Config}=require('@remotion/cli/config');const path=require('path');
Config.overrideWebpackConfig((c)=>({...c,resolve:{...c.resolve,symlinks:false,modules:[path.join(__dirname,'node_modules'),'node_modules']}}));
