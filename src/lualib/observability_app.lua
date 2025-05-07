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
local service = require 'observability.service'
local skynet = require 'skynet'
local mc_admin = require 'mc.mc_admin'
local utils_core = require 'utils.core'
local server_mdb = require 'mdb_server.server'
local receiver_mdb = require 'mdb_server.receiver'
local log = require 'mc.logging'
local context = require 'mc.context'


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
        receiver_mdb:test_submit_data(object, ctx)
    end
    )
end

function observability:init()
    log:notice('observability init start')
    self.super.init(self)
    -- 依赖检查
    self:check_dependencies()

    self.module_name = 'observability'

    -- 服务端属性初始化
    server_mdb:init(self.db, self.bus)

    -- 接收端属性初始化
    receiver_mdb:init(self.db, self.bus)

    -- 注册方法
    self:method_register()

    log:notice('observability init success')
end

return observability
