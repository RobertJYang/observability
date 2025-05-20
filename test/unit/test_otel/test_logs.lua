-- Copyright (c) 2025 Huawei Technologies Co., Ltd.
-- openUBMC is licensed under Mulan PSL v2.
-- You can use this software according to the terms and conditions of the Mulan PSL v2.
-- You may obtain a copy of Mulan PSL v2 at:
--         http://license.coscl.org.cn/MulanPSL2
-- THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
-- EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
-- MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
-- See the Mulan PSL v2 for more details.
local lu = require 'luaunit'
local otel_logs = require 'otel.logs'
local utils = require 'mc.utils'
TestLogs = {}

local SEVERITY_TRACE = 1
local SEVERITY_DEBUG = 5
local SEVERITY_INFO = 9
local SEVERITY_WARN = 13
local SEVERITY_ERROR = 17
local SEVERITY_FATAL = 21

function TestLogs:setupClass()
    self.logger = otel_logs.create_otel_logger('test_app')
end

function TestLogs:test_create_logger()
    self.logger:log(SEVERITY_TRACE, 'test_app trace log')
    self.logger:flush()
    local file = io.open('./otel_logs.txt', 'r')
    lu.assertNotNil(file)
    local res = file:read('a*')
    lu.assertNotNil(res:match('name             : test_app'))

    local logger = otel_logs.create_otel_logger('test_app2')
    logger:log(SEVERITY_TRACE, 'test_app2 trace log')
    logger:flush()
    local file2 = io.open('./otel_logs.txt', 'r')
    lu.assertNotNil(file2)
    res = file2:read('a*')
    lu.assertNotNil(res:match('name             : test_app2'))
    lu.assertNotNil(res:match('body               : test_app2 trace log'))

    self.logger:log(SEVERITY_TRACE, 'test_app trace log2')
    self.logger:flush()
    res = file:read('a*')
    lu.assertNotNil(res:match('name             : test_app'))
    lu.assertNotNil(res:match('body               : test_app trace log2'))
end

function TestLogs:test_trace_logs()
    self.logger:log(SEVERITY_TRACE, 'test opentelemetry trace log', {key1 = 'key1_value'})
    self.logger:flush()
    local file = io.open('./otel_logs.txt', 'r')
    lu.assertNotNil(file)
    local res = file:read('a*')
    lu.assertNotNil(res:match('severity_num       : 1'))
    lu.assertNotNil(res:match('severity_text      : TRACE'))
    lu.assertNotNil(res:match('key1: key1_value'))
    lu.assertNotNil(res:match('body               : test opentelemetry trace log'))
end

function TestLogs:test_debug_logs()
    self.logger:log(SEVERITY_DEBUG, 'test opentelemetry debug log', {key2 = 'key2_value'})
    self.logger:flush()
    local file = io.open('./otel_logs.txt', 'r')
    lu.assertNotNil(file)
    local res = file:read('a*')
    lu.assertNotNil(res:match('severity_num       : 5'))
    lu.assertNotNil(res:match('severity_text      : DEBUG'))
    lu.assertNotNil(res:match('key2: key2_value'))
    lu.assertNotNil(res:match('body               : test opentelemetry debug log'))
end

function TestLogs:test_info_logs()
    self.logger:log(SEVERITY_INFO, 'test opentelemetry info log', {key3 = 'key3_value'})
    self.logger:flush()
    local file = io.open('./otel_logs.txt', 'r')
    lu.assertNotNil(file)
    local res = file:read('a*')
    lu.assertNotNil(res:match('severity_num       : 9'))
    lu.assertNotNil(res:match('severity_text      : INFO'))
    lu.assertNotNil(res:match('key3: key3_value'))
    lu.assertNotNil(res:match('body               : test opentelemetry info log'))
end

function TestLogs:test_warn_logs()
    self.logger:log(SEVERITY_WARN, 'test opentelemetry warn log', {key4 = 'key4_value'})
    self.logger:flush()
    local file = io.open('./otel_logs.txt', 'r')
    lu.assertNotNil(file)
    local res = file:read('a*')
    lu.assertNotNil(res:match('severity_num       : 13'))
    lu.assertNotNil(res:match('severity_text      : WARN'))
    lu.assertNotNil(res:match('key4: key4_value'))
    lu.assertNotNil(res:match('body               : test opentelemetry warn log'))
end

function TestLogs:test_error_logs()
    self.logger:log(SEVERITY_ERROR, 'test opentelemetry error log', {key5 = 'key5_value'})
    self.logger:flush()
    local file = io.open('./otel_logs.txt', 'r')
    lu.assertNotNil(file)
    local res = file:read('a*')
    lu.assertNotNil(res:match('severity_num       : 17'))
    lu.assertNotNil(res:match('severity_text      : ERROR'))
    lu.assertNotNil(res:match('key5: key5_value'))
    lu.assertNotNil(res:match('body               : test opentelemetry error log'))
end

function TestLogs:test_fatal_logs()
    self.logger:log(SEVERITY_FATAL, 'test opentelemetry fatal log', {key6 = 'key6_value'})
    self.logger:flush()
    local file = io.open('./otel_logs.txt', 'r')
    lu.assertNotNil(file)
    local res = file:read('a*')
    lu.assertNotNil(res:match('severity_num       : 21'))
    lu.assertNotNil(res:match('severity_text      : FATAL'))
    lu.assertNotNil(res:match('key6: key6_value'))
    lu.assertNotNil(res:match('body               : test opentelemetry fatal log'))
end

function TestLogs:teardownClass()
    utils.remove_file('./otel_logs.txt')
end