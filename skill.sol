pragma solidity ^0.8.0;

library TransferHelper {
    function safeTransfer(address token, address to, uint256 value) internal {
        (bool success, bytes memory data) = token.call(
            abi.encodeWithSelector(0xa9059cbb, to, value)
        );
        require(
            success && (data.length == 0 || abi.decode(data, (bool))),
            "TransferHelper: TRANSFER_FAILED"
        );
    }

    function safeTransferFrom(
        address token,
        address from,
        address to,
        uint256 value
    ) internal {
        (bool success, bytes memory data) = token.call(
            abi.encodeWithSelector(0x23b872dd, from, to, value)
        );
        require(
            success && (data.length == 0 || abi.decode(data, (bool))),
            "TransferHelper: TRANSFER_FROM_FAILED"
        );
    }

    function safeTransferETH(address to, uint256 value) internal {
        (bool success, ) = to.call{value: value}(new bytes(0));
        require(success, "TransferHelper: ETH_TRANSFER_FAILED");
    }
}

interface IPortal {
    function newTokenV2(
        Launchpad.NewTokenV2Params calldata params
    ) external payable returns (address token);

    function newTokenV5(
        Launchpad.NewTokenV5Params calldata params
    ) external payable returns (address token);

    function swapExactInput(
        Launchpad.ExactInputParams calldata params
    ) external payable returns (uint256 outputAmount);
}

interface IPortalView {
    enum TokenStatus {
        Invalid,
        Tradable,
        InDuel,
        Killed,
        DEX,
        Staged
    }

    enum TokenVersion {
        TOKEN_LEGACY_MINT_NO_PERMIT,
        TOKEN_LEGACY_MINT_NO_PERMIT_DUPLICATE,
        TOKEN_V2_PERMIT,
        TOKEN_GOPLUS,
        TOKEN_TAXED,
        TOKEN_TAXED_V2
    }

    struct TokenStateV6 {
        TokenStatus status;
        uint256 reserve;
        uint256 circulatingSupply;
        uint256 price;
        TokenVersion tokenVersion;
        uint256 r;
        uint256 h;
        uint256 k;
        uint256 dexSupplyThresh;
        address quoteTokenAddress;
        bool nativeToQuoteSwapEnabled;
        bytes32 extensionID;
        uint256 taxRate;
        address pool;
        uint256 progress;
    }

    function getTokenV6(
        address token
    ) external view returns (TokenStateV6 memory state);
}

interface IPancakeRouter {
    function swapExactTokensForTokensSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external;

    function swapExactETHForTokensSupportingFeeOnTransferTokens(
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external payable;

    function swapExactTokensForETHSupportingFeeOnTransferTokens(
        uint256 amountIn,
        uint256 amountOutMin,
        address[] calldata path,
        address to,
        uint256 deadline
    ) external;
}

interface IPancakeV3Router {
    struct ExactInputSingleParams {
        address tokenIn;
        address tokenOut;
        uint24 fee;
        address recipient;
        uint256 deadline;
        uint256 amountIn;
        uint256 amountOutMinimum;
        uint160 sqrtPriceLimitX96;
    }

    function exactInputSingle(
        ExactInputSingleParams calldata params
    ) external returns (uint256 amountOut);
}

interface IWBNB {
    function deposit() external payable;

    function withdraw(uint256 amount) external;
}

contract Launchpad {
    address public constant PORTAL = 0xe2cE6ab80874Fa9Fa2aAE65D277Dd6B8e65C9De0;

    enum DexThreshType {
        TWO_THIRDS,
        FOUR_FIFTHS,
        HALF,
        _95_PERCENT,
        _81_PERCENT,
        _1_PERCENT
    }

    enum MigratorType {
        V3_MIGRATOR,
        V2_MIGRATOR
    }

    enum DEXId {
        DEX0,
        DEX1,
        DEX2
    }

    enum V3LPFeeProfile {
        LP_FEE_PROFILE_STANDARD,
        LP_FEE_PROFILE_LOW,
        LP_FEE_PROFILE_HIGH
    }

    struct NewTokenV2Params {
        string name;
        string symbol;
        string meta;
        DexThreshType dexThresh;
        bytes32 salt;
        uint16 taxRate;
        MigratorType migratorType;
        address quoteToken;
        uint256 quoteAmt;
        address beneficiary;
        bytes permitData;
    }

    struct NewTokenV5Params {
        string name;
        string symbol;
        string meta;
        DexThreshType dexThresh;
        bytes32 salt;
        uint16 taxRate;
        MigratorType migratorType;
        address quoteToken;
        uint256 quoteAmt;
        address beneficiary;
        bytes permitData;
        bytes32 extensionID;
        bytes extensionData;
        DEXId dexId;
        V3LPFeeProfile lpFeeProfile;
        uint64 taxDuration;
        uint64 antiFarmerDuration;
        uint16 mktBps;
        uint16 deflationBps;
        uint16 dividendBps;
        uint16 lpBps;
        uint256 minimumShareBalance;
    }

    struct ExactInputParams {
        address inputToken;
        address outputToken;
        uint256 inputAmount;
        uint256 minOutputAmount;
        bytes permitData;
    }

    struct TokenCreationData {
        string name;
        string symbol;
        string meta;
        uint16 taxRate;
        uint16 mktBps;
        uint16 deflationBps;
        uint16 lpBps;
        uint16 dividendBps;
        uint256 minimumShareBalance;
        bytes32 extensionID;
        bytes extensionData;
        bytes32 salt;
        address beneficiary;
        address quoteToken;
        uint256 quoteAmt;
    }

    event TokenCreated(
        address indexed token,
        string name,
        string symbol,
        uint16 taxRate,
        uint16 dividendBps,
        address quoteToken
    );

    function _createTokenV2(
        TokenCreationData memory data
    ) private returns (address token) {
        NewTokenV2Params memory params = NewTokenV2Params({
            name: data.name,
            symbol: data.symbol,
            meta: data.meta,
            dexThresh: DexThreshType.FOUR_FIFTHS,
            salt: data.salt,
            taxRate: data.taxRate,
            migratorType: MigratorType.V2_MIGRATOR,
            quoteToken: data.quoteToken,
            quoteAmt: data.quoteAmt,
            beneficiary: data.beneficiary,
            permitData: ""
        });

        token = IPortal(PORTAL).newTokenV2{value: 0}(params);

        emit TokenCreated(
            token,
            data.name,
            data.symbol,
            data.taxRate,
            0,
            data.quoteToken
        );
    }

    function _createTokenV5(
        TokenCreationData memory data
    ) private returns (address token) {
        NewTokenV5Params memory params = NewTokenV5Params({
            name: data.name,
            symbol: data.symbol,
            meta: data.meta,
            dexThresh: DexThreshType.FOUR_FIFTHS,
            salt: data.salt,
            taxRate: data.taxRate,
            migratorType: data.taxRate == 0
                ? MigratorType.V3_MIGRATOR
                : MigratorType.V2_MIGRATOR,
            quoteToken: data.quoteToken,
            quoteAmt: data.quoteAmt,
            beneficiary: data.beneficiary,
            permitData: "",
            extensionID: data.extensionID,
            extensionData: data.extensionData,
            dexId: DEXId.DEX0,
            lpFeeProfile: V3LPFeeProfile.LP_FEE_PROFILE_STANDARD,
            taxDuration: 365 days * 10,
            antiFarmerDuration: 3 days,
            mktBps: data.mktBps,
            deflationBps: data.deflationBps,
            dividendBps: data.dividendBps,
            lpBps: data.lpBps,
            minimumShareBalance: data.minimumShareBalance
        });

        token = IPortal(PORTAL).newTokenV5{value: 0}(params);

        emit TokenCreated(
            token,
            data.name,
            data.symbol,
            data.taxRate,
            data.dividendBps,
            data.quoteToken
        );
    }

    function createToken(
        TokenCreationData memory data
    ) internal returns (address token) {
        require(data.taxRate <= 1000, "Tax rate: 0-1000 bps");
        if (data.taxRate > 0) {
            require(
                data.mktBps +
                    data.dividendBps +
                    data.deflationBps +
                    data.lpBps ==
                    10000,
                "mktBps + dividendBps + deflationBps + lpBps must equal 10000"
            );
            if (data.dividendBps > 0) {
                require(
                    data.minimumShareBalance >= 10_000 ether,
                    "Min share balance >= 10k tokens"
                );
            }
        }
        token = _createTokenV5(data);
    }

    function _buyTokens(
        address token,
        uint256 ethAmount
    ) internal returns (uint256 tokensReceived) {
        ExactInputParams memory params = ExactInputParams({
            inputToken: address(0),
            outputToken: token,
            inputAmount: ethAmount,
            minOutputAmount: 0,
            permitData: bytes("")
        });

        tokensReceived = IPortal(PORTAL).swapExactInput{value: ethAmount}(params);
    }
}

contract FlapSkill is Launchpad {
    enum QuoteAsset {
        USDT,
        BNB
    }

    address public constant USDT = 0x55d398326f99059fF775485246999027B3197955;
    address public constant WBNB = 0xbb4CdB9CBd36B01bD1cBaEBF2De08d9173bc095c;
    address public constant PANCAKE_ROUTER =
        0x10ED43C718714eb63d5aA57B78B54704E256024E;
    address public constant PANCAKE_V3_ROUTER =
        0x1b81D678ffb9C0263b24A97847620C99d213eB14;
    uint24 public constant FEE_TIER_V3 = 2500;

    constructor() {}

    receive() external payable {}

    function _isTokenMigratedToDex(address token) internal view returns (bool) {
        IPortalView.TokenStateV6 memory state = IPortalView(PORTAL).getTokenV6(
            token
        );
        return state.status == IPortalView.TokenStatus.DEX;
    }

    function _isTokenV3Dex(address token) internal view returns (bool) {
        if (!_isTokenMigratedToDex(token)) return false;
        IPortalView.TokenStateV6 memory state = IPortalView(PORTAL).getTokenV6(
            token
        );
        return state.taxRate == 0;
    }

    function createToken(
        string memory _name,
        string memory _symbol,
        string memory _meta,
        address _feeTo,
        bytes32 _salt,
        uint16 _taxRate,
        uint16 _mktBps,
        uint16 _dividendBps,
        uint16 _deflationBps,
        uint16 _lpBps,
        uint256 _minimumShareBalance
    ) external returns (address token) {
        token =
            createTokenWithQuote(
                _name,
                _symbol,
                _meta,
                _feeTo,
                _salt,
                _taxRate,
                _mktBps,
                _dividendBps,
                _deflationBps,
                _lpBps,
                _minimumShareBalance,
                uint8(QuoteAsset.USDT)
            );
    }

    function createTokenWithQuote(
        string memory _name,
        string memory _symbol,
        string memory _meta,
        address _feeTo,
        bytes32 _salt,
        uint16 _taxRate,
        uint16 _mktBps,
        uint16 _dividendBps,
        uint16 _deflationBps,
        uint16 _lpBps,
        uint256 _minimumShareBalance,
        uint8 _quoteMode
    ) public returns (address token) {
        require(_quoteMode <= uint8(QuoteAsset.BNB), "invalid quoteMode");

        if (_taxRate > 0) {
            require(
                _mktBps + _dividendBps + _deflationBps + _lpBps == 10000,
                "mktBps + dividendBps + deflationBps + lpBps must equal 10000"
            );
            if (_dividendBps > 0) {
                require(
                    _minimumShareBalance >= 10_000 ether,
                    "Min share balance >= 10k tokens when dividendBps > 0"
                );
            }
        }

        bool taxed = _taxRate > 0;
        address quoteToken = _quoteMode == uint8(QuoteAsset.BNB)
            ? address(0)
            : USDT;

        TokenCreationData memory data;
        data.name = _name;
        data.symbol = _symbol;
        data.meta = _meta;
        data.taxRate = _taxRate;
        data.mktBps = taxed ? _mktBps : 0;
        data.deflationBps = taxed ? _deflationBps : 0;
        data.lpBps = taxed ? _lpBps : 0;
        data.dividendBps = taxed ? _dividendBps : 0;
        data.minimumShareBalance = taxed ? _minimumShareBalance : 0;
        data.extensionID = bytes32(0);
        data.extensionData = "";
        data.salt = _salt;
        data.beneficiary = _feeTo;
        data.quoteToken = quoteToken;
        data.quoteAmt = 0;

        token = createToken(data);
    }

    function buyTokens(address _token, uint256 _usdtAmount) external {
        buyTokensByUSDT(_token, _usdtAmount);
    }

    function buyTokensByUSDT(address _token, uint256 _usdtAmount) public {
        TransferHelper.safeTransferFrom(
            USDT,
            msg.sender,
            address(this),
            _usdtAmount
        );
        _doBuy(_token, _usdtAmount, msg.sender, QuoteAsset.USDT);
    }

    function buyTokensByBNB(address _token) external payable {
        require(msg.value > 0, "zero bnb");
        _doBuy(_token, msg.value, msg.sender, QuoteAsset.BNB);
    }

    function _doBuy(
        address _token,
        uint256 _amount,
        address _recipient,
        QuoteAsset _quoteAsset
    ) internal {
        if (_quoteAsset == QuoteAsset.USDT) {
            if (_isTokenV3Dex(_token)) {
                _approve(USDT, PANCAKE_V3_ROUTER, _amount);
                IPancakeV3Router(PANCAKE_V3_ROUTER).exactInputSingle(
                    IPancakeV3Router.ExactInputSingleParams({
                        tokenIn: USDT,
                        tokenOut: _token,
                        fee: FEE_TIER_V3,
                        recipient: _recipient,
                        deadline: block.timestamp,
                        amountIn: _amount,
                        amountOutMinimum: 0,
                        sqrtPriceLimitX96: 0
                    })
                );
                return;
            }

            if (_isTokenMigratedToDex(_token)) {
                _approve(USDT, PANCAKE_ROUTER, _amount);
                address[] memory path = new address[](2);
                path[0] = USDT;
                path[1] = _token;
                IPancakeRouter(PANCAKE_ROUTER)
                    .swapExactTokensForTokensSupportingFeeOnTransferTokens(
                        _amount,
                        0,
                        path,
                        _recipient,
                        block.timestamp
                    );
                return;
            }

            _approve(USDT, PORTAL, _amount);
            uint256 tokensReceived = _buyTokensWithUSDTInternal(_token, _amount);
            TransferHelper.safeTransfer(_token, _recipient, tokensReceived);
            return;
        }

        if (_isTokenV3Dex(_token)) {
            IWBNB(WBNB).deposit{value: _amount}();
            _approve(WBNB, PANCAKE_V3_ROUTER, _amount);
            IPancakeV3Router(PANCAKE_V3_ROUTER).exactInputSingle(
                IPancakeV3Router.ExactInputSingleParams({
                    tokenIn: WBNB,
                    tokenOut: _token,
                    fee: FEE_TIER_V3,
                    recipient: _recipient,
                    deadline: block.timestamp,
                    amountIn: _amount,
                    amountOutMinimum: 0,
                    sqrtPriceLimitX96: 0
                })
            );
            return;
        }

        if (_isTokenMigratedToDex(_token)) {
            address[] memory path = new address[](2);
            path[0] = WBNB;
            path[1] = _token;
            IPancakeRouter(PANCAKE_ROUTER)
                .swapExactETHForTokensSupportingFeeOnTransferTokens{value: _amount}(
                0,
                path,
                _recipient,
                block.timestamp
            );
            return;
        }

        uint256 portalTokens = _buyTokens(_token, _amount);
        TransferHelper.safeTransfer(_token, _recipient, portalTokens);
    }

    function _approve(address token, address spender, uint256 amount) internal {
        (bool success, ) = token.call(
            abi.encodeWithSelector(0x095ea7b3, spender, amount)
        );
        require(success, "Approve failed");
    }

    function _buyTokensWithUSDTInternal(
        address token,
        uint256 usdtAmount
    ) internal returns (uint256 tokensReceived) {
        ExactInputParams memory params = ExactInputParams({
            inputToken: USDT,
            outputToken: token,
            inputAmount: usdtAmount,
            minOutputAmount: 0,
            permitData: bytes("")
        });
        tokensReceived = IPortal(PORTAL).swapExactInput{value: 0}(params);
    }

    function sellTokens(address _token, uint256 _tokenAmount) external {
        sellTokensToUSDT(_token, _tokenAmount);
    }

    function sellTokensToUSDT(
        address _token,
        uint256 _tokenAmount
    ) public returns (uint256 usdtToRecipient) {
        TransferHelper.safeTransferFrom(
            _token,
            msg.sender,
            address(this),
            _tokenAmount
        );
        usdtToRecipient = _doSell(
            _token,
            _tokenAmount,
            msg.sender,
            QuoteAsset.USDT
        );
    }

    function sellTokensToBNB(
        address _token,
        uint256 _tokenAmount
    ) public returns (uint256 bnbToRecipient) {
        TransferHelper.safeTransferFrom(
            _token,
            msg.sender,
            address(this),
            _tokenAmount
        );
        bnbToRecipient = _doSell(
            _token,
            _tokenAmount,
            msg.sender,
            QuoteAsset.BNB
        );
    }

    function _doSell(
        address _token,
        uint256 _tokenAmount,
        address _recipient,
        QuoteAsset _quoteAsset
    ) internal returns (uint256 outToRecipient) {
        if (_quoteAsset == QuoteAsset.USDT) {
            if (_isTokenV3Dex(_token)) {
                _approve(_token, PANCAKE_V3_ROUTER, _tokenAmount);
                outToRecipient = IPancakeV3Router(PANCAKE_V3_ROUTER)
                    .exactInputSingle(
                        IPancakeV3Router.ExactInputSingleParams({
                            tokenIn: _token,
                            tokenOut: USDT,
                            fee: FEE_TIER_V3,
                            recipient: _recipient,
                            deadline: block.timestamp,
                            amountIn: _tokenAmount,
                            amountOutMinimum: 0,
                            sqrtPriceLimitX96: 0
                        })
                    );
                return outToRecipient;
            }

            if (_isTokenMigratedToDex(_token)) {
                _approve(_token, PANCAKE_ROUTER, _tokenAmount);
                address[] memory path = new address[](2);
                path[0] = _token;
                path[1] = USDT;
                IPancakeRouter(PANCAKE_ROUTER)
                    .swapExactTokensForTokensSupportingFeeOnTransferTokens(
                        _tokenAmount,
                        0,
                        path,
                        _recipient,
                        block.timestamp
                    );
                return 0;
            }

            _approve(_token, PORTAL, _tokenAmount);
            ExactInputParams memory usdtParams = ExactInputParams({
                inputToken: _token,
                outputToken: USDT,
                inputAmount: _tokenAmount,
                minOutputAmount: 0,
                permitData: bytes("")
            });
            outToRecipient = IPortal(PORTAL).swapExactInput{value: 0}(usdtParams);
            TransferHelper.safeTransfer(USDT, _recipient, outToRecipient);
            return outToRecipient;
        }

        if (_isTokenV3Dex(_token)) {
            _approve(_token, PANCAKE_V3_ROUTER, _tokenAmount);
            uint256 wbnbOut = IPancakeV3Router(PANCAKE_V3_ROUTER)
                .exactInputSingle(
                    IPancakeV3Router.ExactInputSingleParams({
                        tokenIn: _token,
                        tokenOut: WBNB,
                        fee: FEE_TIER_V3,
                        recipient: address(this),
                        deadline: block.timestamp,
                        amountIn: _tokenAmount,
                        amountOutMinimum: 0,
                        sqrtPriceLimitX96: 0
                    })
                );
            IWBNB(WBNB).withdraw(wbnbOut);
            TransferHelper.safeTransferETH(_recipient, wbnbOut);
            return wbnbOut;
        }

        if (_isTokenMigratedToDex(_token)) {
            _approve(_token, PANCAKE_ROUTER, _tokenAmount);
            address[] memory path = new address[](2);
            path[0] = _token;
            path[1] = WBNB;
            uint256 beforeBalance = address(this).balance;
            IPancakeRouter(PANCAKE_ROUTER)
                .swapExactTokensForETHSupportingFeeOnTransferTokens(
                    _tokenAmount,
                    0,
                    path,
                    address(this),
                    block.timestamp
                );
            uint256 bnbOut = address(this).balance - beforeBalance;
            if (bnbOut > 0) {
                TransferHelper.safeTransferETH(_recipient, bnbOut);
            }
            return bnbOut;
        }

        _approve(_token, PORTAL, _tokenAmount);
        ExactInputParams memory bnbParams = ExactInputParams({
            inputToken: _token,
            outputToken: address(0),
            inputAmount: _tokenAmount,
            minOutputAmount: 0,
            permitData: bytes("")
        });
        outToRecipient = IPortal(PORTAL).swapExactInput{value: 0}(bnbParams);
        if (outToRecipient > 0) {
            TransferHelper.safeTransferETH(_recipient, outToRecipient);
        }
        return outToRecipient;
    }

    function _balanceOf(
        address token,
        address account
    ) internal view returns (uint256) {
        (bool success, bytes memory data) = token.staticcall(
            abi.encodeWithSelector(0x70a08231, account)
        );
        require(success && data.length >= 32, "balanceOf failed");
        return abi.decode(data, (uint256));
    }

    function sellTokensByPercent(
        address _token,
        uint256 _percentBps
    ) external returns (uint256 usdtReceived) {
        usdtReceived = sellTokensByPercentToUSDT(_token, _percentBps);
    }

    function sellTokensByPercentToUSDT(
        address _token,
        uint256 _percentBps
    ) public returns (uint256 usdtReceived) {
        require(_percentBps > 0 && _percentBps <= 10000, "invalid percent");
        uint256 balance = _balanceOf(_token, msg.sender);
        uint256 amount = (balance * _percentBps) / 10000;
        require(amount > 0, "zero amount");
        TransferHelper.safeTransferFrom(_token, msg.sender, address(this), amount);
        usdtReceived = _doSell(_token, amount, msg.sender, QuoteAsset.USDT);
    }

    function sellTokensByPercentToBNB(
        address _token,
        uint256 _percentBps
    ) public returns (uint256 bnbReceived) {
        require(_percentBps > 0 && _percentBps <= 10000, "invalid percent");
        uint256 balance = _balanceOf(_token, msg.sender);
        uint256 amount = (balance * _percentBps) / 10000;
        require(amount > 0, "zero amount");
        TransferHelper.safeTransferFrom(_token, msg.sender, address(this), amount);
        bnbReceived = _doSell(_token, amount, msg.sender, QuoteAsset.BNB);
    }
}
