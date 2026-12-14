/*
 * Copyright The Athenz Authors
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *     http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */
/* Modified by ctyano <ctyano@duck.com> for the athenz-distribution Web UI showcase. */

const config = require('../../../config/config')();

describe('AuthStrategy Test', () => {
    test('should be able to create Strategy object', () => {
        const AuthStrategy = require('../../../server/handlers/AuthStrategy');
        let authStrategy = new AuthStrategy({}, config, {});
        expect(authStrategy).not.toBeNull();
    });

    test('should return an error when the required header user is missing', () => {
        const AuthStrategy = require('../../../server/handlers/AuthStrategy');
        let authStrategy = new AuthStrategy({}, config, {});
        expect(authStrategy).not.toBeNull();
        const mockUsername = 'test_user';
        const mockEmail = 'user@www.athenz.io';
        let req = {
          session: [],
          headers: [],
        };
        req.headers[config.authUserNameHeader.toLowerCase()] = mockUsername;
        authStrategy.authenticate(req);

        // username
        expect(req.username).toEqual(`${mockUsername}`);
        expect(req.session.shortId).toEqual(`${mockUsername}`);
        expect(req.user.userDomain).toEqual(`${config.userDomain}.${mockUsername}`);

        // email
        expect(req.user.login).toEqual(undefined);

        // header
        expect(req.authUserNameHeader).toEqual(`${config.authUserNameHeader.toLowerCase()}`);
        expect(req.authUserEmailHeader).toEqual(`${config.authUserEmailHeader.toLowerCase()}`);
    });

    test('should return an error when the required header email is missing', () => {
        const AuthStrategy = require('../../../server/handlers/AuthStrategy');
        let authStrategy = new AuthStrategy({}, config, {});
        expect(authStrategy).not.toBeNull();
        const mockUsername = 'test_user';
        const mockEmail = 'user@www.athenz.io';
        let req = {
          session: [],
          headers: [],
        };
        req.headers[config.authUserEmailHeader.toLowerCase()] = mockEmail;
        authStrategy.authenticate(req);

        // username
        expect(req.username).toEqual(undefined);
        expect(req.session.shortId).toEqual(undefined);
        expect(req.user.userDomain).toEqual("user.undefined");

        // email
        expect(req.user.login).toEqual(`${mockEmail}`);

        // header
        expect(req.authUserNameHeader).toEqual(`${config.authUserNameHeader.toLowerCase()}`);
        expect(req.authUserEmailHeader).toEqual(`${config.authUserEmailHeader.toLowerCase()}`);
    });

    test('should extract username and token from headers', () => {
        const AuthStrategy = require('../../../server/handlers/AuthStrategy');
        let authStrategy = new AuthStrategy({}, config, {});
        expect(authStrategy).not.toBeNull();

        const mockUsername = 'test_user';
        const mockEmail = 'user@www.athenz.io';
        let req = {
          session: [],
          headers: [],
        };
        req.headers[config.authUserNameHeader.toLowerCase()] = mockUsername;
        req.headers[config.authUserEmailHeader.toLowerCase()] = mockEmail;
        authStrategy.authenticate(req);

        // username
        expect(req.username).toEqual(`${mockUsername}`);
        expect(req.session.shortId).toEqual(`${mockUsername}`);
        expect(req.user.userDomain).toEqual(`${config.userDomain}.${mockUsername}`);

        // email
        expect(req.user.login).toEqual(`${mockEmail}`);

        // header
        expect(req.authUserNameHeader).toEqual(`${config.authUserNameHeader.toLowerCase()}`);
        expect(req.authUserEmailHeader).toEqual(`${config.authUserEmailHeader.toLowerCase()}`);
    });
});
