-- Copyright (c) 2025 Huawei Technologies Co., Ltd.
-- openUBMC is licensed under Mulan PSL v2.
-- You can use this software according to the terms and conditions of the Mulan PSL v2.
-- You may obtain a copy of Mulan PSL v2 at:
--         http://license.coscl.org.cn/MulanPSL2
-- THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
-- EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
-- MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
-- See the Mulan PSL v2 for more details.

local skynet = require 'skynet'
local class = require 'mc.class'
local log = require 'mc.logging'
local observability_client = require 'observability.client'
local utils = require 'mc.utils'
local mc_context = require 'mc.context'
local utils_core = require 'utils.core'
local file_sec = require 'utils.file'
local vos = require 'utils.vos'
local defs = require 'public.defs'
local certificate_service_type = require 'observability.json_types.CertificateService'

local m = class()

-- 固定配置
local g_fixed_config = {
    '[SERVICE] ',
    '    flush        1',
    '    daemon       Off',
    '    log_level    error',
    '    parsers_file /etc/fluent-bit/parsers.conf',
    '    plugins_file /etc/fluent-bit/plugins.conf',
    '    http_server  Off',
    '    http_listen  127.0.0.1',
    '    http_port    2020',
    '    storage.metrics on\n',
    '[INPUT] ',
    '    name   opentelemetry',
    '    listen ' .. defs.FLUENT_BIT_LISTEN_ADDRESS,
    '    port   ' .. defs.FLUENT_BIT_LISTEN_PORT,
    '',
    '[OUTPUT] ',
    '    name   opentelemetry',
    '    Match  *',
    '    Metrics_uri   /v1/metrics',
    '    Logs_uri      /v1/logs',
    '    Traces_uri    /v1/traces',
    '    Log_response_payload True',
    '    http2         Off',
    '    Tls           On',
    '    Tls.verify    On',
    '    logs_body_key $message',
    '    logs_span_id_message_key  span_id',
    '    logs_trace_id_message_key trace_id',
    '    logs_severity_text_message_key loglevel',
    '    logs_severity_number_message_key lognum\n'
}

function m:ctor(db)
    self.db = db
end

function m:write_config_to_file(config_name, new_config_str, config_path)
    if config_name == nil or new_config_str == nil or config_path == nil then
        log:error('Invalid parameter')
        return false
    end

    local res = file_sec.check_realpath_before_open_s(config_path)
    if res ~= 0 then
        log:error('Check %s realpath failed', config_name)
        return false
    end

    local config_file = file_sec.open_s(config_path, 'a+')
    if config_file == nil then
        log:error('Open %s failed', config_name)
        return false
    end

    local old_config_str = config_file:read('a')
    config_file:close()

    --对比配置是否变化
    if new_config_str == old_config_str then
        log:info('No change in %s', config_name)
        return true
    end

    local tmp_config_path = defs.TMP_OBSERVABILITY_PATH .. config_name
    res = file_sec.check_realpath_before_open_s(tmp_config_path)
    if res ~= 0 then
        log:error('Check tmp %s realpath failed', config_name)
        return false
    end

    local tmp_config_file = file_sec.open_s(tmp_config_path, 'w+')
    if tmp_config_file == nil then
        log:error('Open tmp %s failed', config_name)
        return false
    end
    tmp_config_file:write(new_config_str)
    tmp_config_file:close()

    utils.remove_file(config_path)
    file_sec.move_file_s(tmp_config_path, config_path)
    log:info("Generate %s successfully", config_name)

    return true
end

-- 生成fluent-bit配置文件
function m:generate(need_export)
    local per_config = m.get_persistence_config(self, 0, need_export)
    if per_config == nil then
        return false
    end

    local fixed_config = table.concat(g_fixed_config, '\n')
    local config_path = defs.FLUENT_BIT_CFG_PATH

    local new_config_str = fixed_config .. per_config
    local ok = m:write_config_to_file('fluent-bit.conf', new_config_str, config_path)
    if not ok then
        log:error('Write config to file failed')
        return false
    end

    utils_core.chmod_s(config_path, (utils.S_IRUSR | utils.S_IRGRP))
    return true
end

-- 获取BMC证书路径
local function get_server_cert_path(cert_objs)
    if next(cert_objs) == nil or cert_objs[defs.HTTPS_CERTIFICATES_PATH] == nil then
        log:error('Get SSL certificate objects failed')
        return nil
    end

    return cert_objs[defs.HTTPS_CERTIFICATES_PATH].FilePath
end

local function export_ssl_key()
    local type = certificate_service_type.CertificateUsageType.ManagerSSLCertificate
    local res
    local max_retry = 5 -- 获取失败后重新尝试五次
    local ctx = mc_context.new('observability', '', '127.0.0.1')

    local ok, err = pcall(function ()
        res = observability_client:CertificateServiceCertificateServiceExportCertKeyByFIFO(ctx, type)
    end)

    while (not ok or res == nil or #res.FilePath == 0) and max_retry > 0 do
        log:notice("Export ssl key failed, will try again, err:%s", err)
        max_retry = max_retry + 1
        skynet.sleep(500) -- 5s重试一次
        ok, err = pcall(function ()
            res = observability_client:CertificateServiceCertificateServiceExportCertKeyByFIFO(ctx, type)
        end)
    end

    if not ok or res == nil or #res.FilePath == 0 then
        log:error("Export ssl key failed, err:%s", err)
        return nil
    end

    local retry = 0
    while true do
        skynet.sleep(10) -- 导出key到fifo是异步流程，等待100ms，否则open操作概率性阻塞卡住
        if vos.get_file_accessible(res.FilePath) then
            break
        end
        retry = retry + 1
        if retry >= 10 then
            log:error("Export ssl key timed out")
            return nil
        end
    end
    return res.FilePath
end

local function generate_ssl_key(obj, need_export)
    -- 单向认证无需获取SSL私钥文件
    if obj.TLSMode ~= "mTLS" then
        if vos.get_file_accessible(defs.SSL_KEY_PATH) then
            log:info("Clear ssl key")
            utils.remove_file(defs.SSL_KEY_PATH)
        end
        return true
    end

    -- SSL私钥文件已存在且不需要重新获取时，直接返回
    if vos.get_file_accessible(defs.SSL_KEY_PATH) and not need_export then
        return true
    end

    local file_path = export_ssl_key()
    if not file_path or not vos.get_file_accessible(file_path) then
        log:error("Export ssl key failed")
        return false
    end

    local ret = file_sec.check_realpath_before_open_s(file_path)
    if ret ~= 0 then
        log:error("Check ssl key realpath failed")
        return false
    end

    local key_file = file_sec.open_s(file_path, "r")
    if key_file == nil then
        log:error("Open key file failed")
        return false
    end

    local key_text = key_file:read("*a")
    key_file:close()

    if not vos.get_file_accessible(defs.SSL_KEY_PATH) then
        utils.mkdir(defs.SSL_KEY_PATH, (utils.S_IRUSR | utils.S_IWUSR))
    end

    local ssl_key = file_sec.open_s(defs.SSL_KEY_FILE_PATH, "w")
    if ssl_key == nil then
        log:error("Open ssl key file failed")
        return false
    end

    ssl_key:write(key_text)
    ssl_key:close()
    utils_core.chmod_s(defs.SSL_KEY_FILE_PATH, (utils.S_IRUSR | utils.S_IWUSR))

    return true
end

local function add_tls_config(cfg, obj, need_export)
    -- TLS单向和双向认证配置
    cfg[#cfg + 1] = string.format('    tls.ca_file %s\n', defs.TLS_CA_FILE_PATH)

    -- 双向认证需要加载客户端证书
    if obj.TLSMode == "mTLS" then
        -- 生成私钥文件
        local ok, ret = pcall(function ()
            return generate_ssl_key(obj, need_export)
        end)
        if not ok or not ret then
            log:error("Generate ssl key file failed, ret:%s", ret)
            return false
        end

        -- 获取客户端(BMC)证书路径
        local cert_objs = observability_client:GetCertificateObjects()
        local cert_path = get_server_cert_path(cert_objs)
        if cert_path == nil then
            log:error("Get client certificate path failed")
            return false
        end

        cfg[#cfg + 1] = string.format('    tls.crt_file %s\n', cert_path)
        cfg[#cfg + 1] = string.format('    tls.key_file %s\n', defs.SSL_KEY_FILE_PATH)
    end

    return true
end

-- 获取持久化数据生成配置
function m:get_persistence_config(receiver_id, need_export)
    local observability_obj = self.db:select(self.db.ObservabilityService):first()
    local receiver_obj = self.db:select(self.db.Receivers):where(self.db.Receivers.ReceiverId:eq(receiver_id)):first()
    if observability_obj == nil or receiver_obj == nil then
        log:error("Get observability config failed")
        return nil
    end

    local config = {}
    config[#config + 1] = string.format('    Host %s\n', receiver_obj.Address)
    config[#config + 1] = string.format('    Port %s\n', receiver_obj.Port)

    local ok = add_tls_config(config, observability_obj, need_export)
    if not ok then
        log:error("Add tls config failed")
        return nil
    end

    config[#config + 1] = '\n'
    return table.concat(config)
end

return m