-- Copyright (c) Huawei Technologies Co., Ltd. 2025. All rights reserved.
--
-- this file licensed under the Mulan PSL v2.
-- You can use this software according to the terms and conditions of the Mulan PSL v2.
-- You may obtain a copy of Mulan PSL v2 at: http://license.coscl.org.cn/MulanPSL2
--
-- THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND, EITHER EXPRESS OR
-- IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT, MERCHANTABILITY OR FIT FOR A PARTICULAR
-- PURPOSE.
-- See the Mulan PSL v2 for more details.

local class = require 'mc.class'
local client = require 'observability.client'
local service = require 'observability.service'
local skynet = require 'skynet'
local mc_admin = require 'mc.mc_admin'
local utils = require 'mc.utils'
local context = require 'mc.context'
local utils_core = require 'utils.core'
local server_mdb = require 'mdb_server.server'
local receiver_mdb = require 'mdb_server.receiver'
local log = require 'mc.logging'
local vos = require 'utils.vos'
local m_test = require 'mdb_server.test.submit_test'
local m_control = require 'public.control'
local defs = require 'public.defs'

local observability = class(service)

function observability:check_dependencies()
    if skynet.getenv('TEST_DATA_DIR') ~= nil then
        return
    end

    local admin = mc_admin.new()
    admin:parse_dependency(utils_core.getcwd() .. '/mds/service.json')
    admin:check_dependency(self.bus)
end

function observability:method_register()
    service:ImplReceiversReceiverSubmitTestTelemetryData(function(object, ctx)
        self.m_test:test_submit_data(object, ctx)
    end
    )
end

function observability:remote_monitor()
    --监听CA证书属性变更
    client:OnCertificatePropertiesChanged(function (values, path, intf)
        local expect_path = string.match(path, '^/bmc/kepler/Managers/.+/Certificates/.*$')
        if not expect_path or intf ~= defs.CERTIFICATE_INTERFACE then
            return
        end

        if values['FilePath'] ~= nil then
            self.control:set_state_flag()
        end
    end)

    --监听CA证书接口变更
    client:OnCertificateInterfacesRemoved(function (sender, path)
        local expect_path = string.match(path, '^/bmc/kepler/Managers/.+/Certificates/.*$')
        if not expect_path then
            return
        end

        self.control:set_state_flag()
    end)

    --监听SSL证书属性变更
    client:OnCertificatePropertiesChanged(function (values, path, intf)
        local expect_path = string.match(path, '^/bmc/kepler/Managers/.+/NetworkProtocol/HTTPS/Certificates/1.*$')
        if not expect_path or intf ~= defs.CERTIFICATE_INTERFACE then
            return
        end

        if values['FilePath'] ~= nil then
            self.control:set_state_flag()
        end
    end)
end

function observability:register_port()
    local ok, rsp
    while true do
        ok, rsp = client:PNetworkProtocolNetworkProtocolRegister(context.new(), {ManagerId = 1},
        {"observability", 'tcp', {tonumber(defs.FLUENT_BIT_LISTEN_PORT)}, '', ''})
        if ok then
            log:notice("observability port register successfully")
            break
        end
        skynet.sleep(50)
    end

    if type(rsp) ~= 'table' then
        log:error("register observability port failed: %s", rsp)
        return
    end
end

function observability:init()
    log:notice('observability init start')
    self.super.init(self)
    -- 依赖检查
    self:check_dependencies()

    self.module_name = 'observability'

    self.control = m_control.new(self.db)

    -- 服务端属性初始化
    server_mdb:init(self.db, self.bus)

    -- 接收端属性初始化
    receiver_mdb:init(self.db, self.bus)

    self.m_test = m_test.new(self.db, self.module_name)

    -- 注册方法
    self:method_register()

    -- 注册监听资源树属性函数
    skynet.fork_once(observability.remote_monitor, self)

    -- 生成fluent-bit pid文件，属主为comm_user
    if not vos.get_file_accessible(defs.TMP_OBSERVABILITY_DIR) then
        utils.mkdir(defs.TMP_OBSERVABILITY_DIR, utils.S_IRUSR | utils.S_IWUSR)
        utils_core.chown_s(defs.TMP_OBSERVABILITY_DIR, defs.COMM_USER_UID, defs.COMM_USER_GID)
    end

    if not vos.get_file_accessible(defs.SSL_KEY_PATH) then
        utils.mkdir(defs.SSL_KEY_PATH, utils.S_IRUSR | utils.S_IWUSR)
        utils_core.chown_s(defs.SSL_KEY_PATH, defs.COMM_USER_UID, defs.COMM_USER_GID)
    end

    if not utils_core.is_file(defs.FLUENT_BIT_PID_FILE_PATH) then
        vos.system_s('/bin/sh', '-c', 'touch ' .. defs.FLUENT_BIT_PID_FILE_PATH)
        utils_core.chown_s(defs.FLUENT_BIT_PID_FILE_PATH, defs.COMM_USER_UID, defs.COMM_USER_GID)
    end

    -- 注册输入插件监听端口
    skynet.fork_once(observability.register_port, self)

    log:notice('observability init success')
end

return observability
