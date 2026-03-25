let userController = require('../controllers/users')
let jwt = require('jsonwebtoken')
const fs = require('fs')
const path = require('path')
const publicKey = fs.readFileSync(path.join(__dirname, '..', 'keys', 'public.pem'))

function extractToken(header) {
    if (!header) return null;
    if (header.startsWith('Bearer ')) {
        return header.slice(7).trim();
    }
    return header.trim();
}
module.exports = {
    CheckLogin: async function (req, res, next) {
        try {
            let token = extractToken(req.headers.authorization);
            if (!token) {
                res.status(404).send({
                    message: "ban chua dang nhap"
                })
                return;
            }
            let result = jwt.verify(token, publicKey, {
                algorithms: ['RS256']
            })
            let user = await userController.GetAnUserById(result.id);
            if (!user) {
                res.status(404).send({
                    message: "ban chua dang nhap"
                })
                return;
            }
            req.user = user;
            next()
        } catch (error) {
            res.status(404).send({
                message: "ban chua dang nhap"
            })
        }
    }
}
